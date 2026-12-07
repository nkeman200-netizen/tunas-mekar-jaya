<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\OrderDto;
use App\Exceptions\ApiDomainException;
use App\Services\Notification\NotificationService;
use App\Services\Support\OrderQuerySupport;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class OrderTrackingService
{
    /** @var list<string> */
    private const ALLOWED_TABS = [
        'all',
        'unpaid',
        'processing',
        'in_delivery',
        'completed',
        'cancelled',
    ];

    private OrderPaymentService $orderPaymentService;
    private CartService $cartService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private NotificationService $notificationService;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?OrderPaymentService $orderPaymentService = null,
        ?CartService $cartService = null,
        ?BaseConnection $db = null,
        ?NotificationService $notificationService = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                      = $db ?? db_connect();
        $this->orderPaymentService = $orderPaymentService ?? Services::orderPaymentService();
        $this->cartService         = $cartService ?? Services::cartService();
        $this->db                  = $conn;
        $this->notificationService = $notificationService ?? Services::notificationService();
    }

    /**
     * @param array<string, mixed> $query
     *
     * @return array{
     *     items: list<array<string, mixed>>,
     *     page: int,
     *     per_page: int,
     *     total: int
     * }
     */
    public function listCustomerOrders(int $userId, array $query = []): array
    {
        $parsed = OrderQuerySupport::parseListQuery($query, self::ALLOWED_TABS, 'Parameter filter pesanan tidak valid.');

        // Lazy expiry pra-query agar tab `unpaid` / `cancelled` & total selalu akurat (C3)
        $this->expireDueOrdersForCustomer($userId);

        $builder = $this->db->table('orders')
            ->where('user_id', $userId);

        $this->applyTabFilter($builder, $parsed['tab'], 'status');
        OrderQuerySupport::applySearchFilter($builder, $this->db, $parsed['q'], ['order_code', 'tracking_number'], 'orders.id');

        $total = $builder->countAllResults(false);
        $rows  = $builder->orderBy('created_at', 'DESC')
            ->orderBy('id', 'DESC')
            ->limit($parsed['per_page'], ($parsed['page'] - 1) * $parsed['per_page'])
            ->get()
            ->getResultArray();

        $itemsMap = OrderQuerySupport::loadOrderItemsMap($this->db, $rows);
        $items    = array_map(
            static fn (array $row): array => OrderDto::fromRows(
                $row,
                $itemsMap[(int) $row['id']] ?? [],
            ),
            $rows,
        );

        return [
            'items'    => $items,
            'page'     => $parsed['page'],
            'per_page' => $parsed['per_page'],
            'total'    => $total,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function confirmReceived(int $userId, int $orderId): array
    {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $nowSql = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            $locked = $this->db->query('SELECT * FROM orders WHERE id = ? FOR UPDATE', [$orderId])->getRowArray();
            if (! is_array($locked) || (int) $locked['user_id'] !== $userId) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            if (
                ! in_array((string) $locked['status'], ['shipped', 'ready_for_pickup'], true)
                || ($locked['payment_status'] ?? '') !== 'paid'
            ) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException(
                    'INVALID_ORDER_STATUS_TRANSITION',
                    'Pesanan hanya dapat dikonfirmasi diterima saat berstatus Dikirim atau Siap Diambil dan sudah lunas.',
                    409,
                );
            }

            $completedAt = ($locked['completed_at'] ?? null) !== null
                ? (string) $locked['completed_at']
                : $nowSql;

            $this->db->table('orders')->where('id', $orderId)->update([
                'status'       => 'completed',
                'completed_at' => $completedAt,
                'updated_at'   => $nowSql,
            ]);

            if ($this->db->transStatus() === false) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memperbarui status penerimaan pesanan.', 500);
            }

            $txActive = false;
            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            log_message('error', "OrderTrackingService::confirmReceived failed orderId={$orderId} userId={$userId}: {$e->getMessage()}");

            throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memperbarui status penerimaan pesanan.', 500);
        }

        $updated = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if (! is_array($updated)) {
            throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memuat ulang data pesanan setelah pembaruan.', 500);
        }

        $this->notificationService->dispatchOrderEvent('order_completed', $updated);

        $items = $this->db->table('order_items')->where('order_id', $orderId)->orderBy('id', 'ASC')->get()->getResultArray();

        return OrderDto::fromRows($updated, $items);
    }

    /**
     * @return array{
     *     added_items: list<array<string, mixed>>,
     *     skipped_items: list<array<string, mixed>>,
     *     cart: array<string, mixed>
     * }
     */
    public function buyAgain(int $userId, int $orderId): array
    {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $nowSql       = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $addedItems   = [];
        $skippedItems = [];
        $errorMap     = [];

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            // Mutex tingkat user seragam dengan CartService::addItem() agar aman terhadap deadlock & uk_cart_items_user_product (C2)
            $this->db->query('SELECT id FROM users WHERE id = ? FOR UPDATE', [$userId])->getRowArray();

            $order = $this->db->table('orders')
                ->where('id', $orderId)
                ->where('user_id', $userId)
                ->get()
                ->getRowArray();

            if (! is_array($order)) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            if ((string) $order['status'] !== 'completed') {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException(
                    'ORDER_NOT_COMPLETED',
                    'Fitur Beli Lagi hanya tersedia untuk pesanan yang sudah selesai.',
                    409,
                );
            }

            $rawOrderItems = $this->db->table('order_items')
                ->select('product_id, product_name, quantity')
                ->where('order_id', $orderId)
                ->orderBy('product_id', 'ASC')
                ->orderBy('id', 'ASC')
                ->get()
                ->getResultArray();

            $aggregated = [];
            foreach ($rawOrderItems as $item) {
                $pid = (int) $item['product_id'];
                if (! isset($aggregated[$pid])) {
                    $aggregated[$pid] = [
                        'product_id'   => $pid,
                        'product_name' => (string) $item['product_name'],
                        'quantity'     => 0,
                    ];
                }
                $aggregated[$pid]['quantity'] += max(1, (int) $item['quantity']);
            }
            ksort($aggregated);

            $productIds = array_keys($aggregated);
            if ($productIds === []) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException(
                    'BUY_AGAIN_UNAVAILABLE',
                    'Pesanan ini tidak memiliki item yang dapat dibeli lagi.',
                    409,
                    ['order' => 'Pesanan ini tidak memiliki item produk.'],
                );
            }

            $lockedCartRows = $this->db->query(
                'SELECT id, product_id, quantity FROM cart_items WHERE user_id = ? ORDER BY product_id ASC FOR UPDATE',
                [$userId],
            )->getResultArray();

            $cartQtyByProduct = [];
            foreach ($lockedCartRows as $cartRow) {
                $cartQtyByProduct[(int) $cartRow['product_id']] = (int) $cartRow['quantity'];
            }

            // Hanya baca katalog tanpa FOR UPDATE agar tidak mengunci baris products/categories yang dipakai CheckoutService
            $placeholders = implode(',', array_fill(0, count($productIds), '?'));
            $productRows  = $this->db->query(
                "SELECT p.id, p.name, p.stock, p.is_active, p.deleted_at, c.is_active AS category_is_active
                 FROM products p
                 INNER JOIN categories c ON c.id = p.category_id
                 WHERE p.id IN ({$placeholders})
                 ORDER BY p.id ASC",
                $productIds,
            )->getResultArray();

            $productsById = [];
            foreach ($productRows as $pRow) {
                $productsById[(int) $pRow['id']] = $pRow;
            }

            foreach ($aggregated as $pid => $req) {
                $requestedQty = $req['quantity'];
                $productName  = $req['product_name'];
                $product      = $productsById[$pid] ?? null;

                if ($product === null || $product['deleted_at'] !== null) {
                    $reason         = 'Produk sudah diarsipkan atau dihapus.';
                    $skippedItems[] = [
                        'product_id'         => $pid,
                        'product_name'       => $productName,
                        'quantity_requested' => $requestedQty,
                        'reason_code'        => 'PRODUCT_ARCHIVED',
                        'reason'             => $reason,
                    ];
                    $errorMap["product_{$pid}"] = $reason;
                    continue;
                }

                $productName = (string) $product['name'];

                if ((int) $product['is_active'] !== 1 || (int) $product['category_is_active'] !== 1) {
                    $reason         = 'Produk atau kategorinya sedang dinonaktifkan.';
                    $skippedItems[] = [
                        'product_id'         => $pid,
                        'product_name'       => $productName,
                        'quantity_requested' => $requestedQty,
                        'reason_code'        => 'PRODUCT_INACTIVE',
                        'reason'             => $reason,
                    ];
                    $errorMap["product_{$pid}"] = $reason;
                    continue;
                }

                $stock = (int) $product['stock'];
                if ($stock <= 0) {
                    $reason         = 'Stok produk sedang habis.';
                    $skippedItems[] = [
                        'product_id'         => $pid,
                        'product_name'       => $productName,
                        'quantity_requested' => $requestedQty,
                        'reason_code'        => 'OUT_OF_STOCK',
                        'reason'             => $reason,
                    ];
                    $errorMap["product_{$pid}"] = $reason;
                    continue;
                }

                $maxAllowedInCart  = min($stock, CartService::MAX_QUANTITY_PER_ITEM);
                $currentCartQty    = $cartQtyByProduct[$pid] ?? 0;
                $remainingCapacity = max(0, $maxAllowedInCart - $currentCartQty);

                if ($remainingCapacity <= 0) {
                    $reason         = "Jumlah produk di keranjang sudah mencapai batas maksimum ({$maxAllowedInCart} unit).";
                    $skippedItems[] = [
                        'product_id'         => $pid,
                        'product_name'       => $productName,
                        'quantity_requested' => $requestedQty,
                        'reason_code'        => 'CART_CAPACITY_REACHED',
                        'reason'             => $reason,
                    ];
                    $errorMap["product_{$pid}"] = $reason;
                    continue;
                }

                $qtyToAdd = min($requestedQty, $remainingCapacity);
                $newQty   = $currentCartQty + $qtyToAdd;

                $this->db->query(
                    'INSERT INTO cart_items (user_id, product_id, quantity, created_at, updated_at)
                     VALUES (?, ?, ?, ?, ?)
                     ON DUPLICATE KEY UPDATE quantity = VALUES(quantity), updated_at = VALUES(updated_at)',
                    [$userId, $pid, $newQty, $nowSql, $nowSql],
                );

                $cartQtyByProduct[$pid] = $newQty;
                $addedItems[]           = [
                    'product_id'         => $pid,
                    'product_name'       => $productName,
                    'quantity_requested' => $requestedQty,
                    'quantity_added'     => $qtyToAdd,
                    'cart_quantity'      => $newQty,
                    'capped'             => $qtyToAdd < $requestedQty,
                ];
            }

            if ($this->db->transStatus() === false) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('CART_UPDATE_FAILED', 'Gagal menambahkan produk ke keranjang.', 500);
            }

            if ($addedItems === []) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException(
                    'BUY_AGAIN_UNAVAILABLE',
                    'Tidak ada produk dari pesanan ini yang dapat ditambahkan ke keranjang.',
                    409,
                    $errorMap,
                );
            }

            $txActive = false;
            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            log_message('error', "OrderTrackingService::buyAgain failed orderId={$orderId} userId={$userId}: {$e->getMessage()}");

            throw new ApiDomainException('CART_UPDATE_FAILED', 'Gagal menambahkan produk ke keranjang.', 500);
        }

        return [
            'added_items'   => $addedItems,
            'skipped_items' => $skippedItems,
            'cart'          => $this->cartService->getCart($userId),
        ];
    }

    private function expireDueOrdersForCustomer(int $userId): void
    {
        $nowUtc = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $nowUtc->format('Y-m-d H:i:s');

        $dueRows = $this->db->table('orders')
            ->select('id')
            ->where('user_id', $userId)
            ->where('status', 'pending_payment')
            ->where('expires_at <=', $nowSql)
            ->orderBy('id', 'ASC')
            ->limit(100)
            ->get()
            ->getResultArray();

        foreach ($dueRows as $row) {
            $dueOrderId = (int) $row['id'];
            try {
                $this->orderPaymentService->expireUnpaidOrderAtomically($dueOrderId, $nowUtc);
            } catch (Throwable $e) {
                log_message('error', "Lazy auto-cancel order #{$dueOrderId} for user #{$userId} failed: {$e->getMessage()}");
            }
        }
    }

    /**
     * @param object $builder
     */
    private function applyTabFilter(object $builder, string $tab, string $column): void
    {
        switch ($tab) {
            case 'unpaid':
                $builder->where($column, 'pending_payment');
                break;
            case 'processing':
                $builder->whereIn($column, ['processing', 'cancel_requested']);
                break;
            case 'in_delivery':
                $builder->whereIn($column, ['shipped', 'ready_for_pickup']);
                break;
            case 'completed':
                $builder->where($column, 'completed');
                break;
            case 'cancelled':
                $builder->where($column, 'cancelled');
                break;
            case 'all':
            default:
                break;
        }
    }
}
