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

final class AdminOrderService
{
    /** @var list<string> */
    private const ALLOWED_TABS = [
        'all',
        'unpaid',
        'processing',
        'cancel_requested',
        'in_delivery',
        'completed',
        'cancelled',
    ];

    /** @var list<string> */
    private const ALLOWED_TARGET_STATUSES = [
        'shipped',
        'ready_for_pickup',
        'completed',
    ];

    private OrderPaymentService $orderPaymentService;
    private OrderAutoCancelService $orderAutoCancelService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private NotificationService $notificationService;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?OrderPaymentService $orderPaymentService = null,
        ?OrderAutoCancelService $orderAutoCancelService = null,
        ?BaseConnection $db = null,
        ?NotificationService $notificationService = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                         = $db ?? db_connect();
        $this->orderPaymentService    = $orderPaymentService ?? Services::orderPaymentService();
        $this->orderAutoCancelService = $orderAutoCancelService ?? Services::orderAutoCancelService();
        $this->db                     = $conn;
        $this->notificationService    = $notificationService ?? Services::notificationService();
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
    public function listOrders(array $query = []): array
    {
        $parsed = OrderQuerySupport::parseListQuery($query, self::ALLOWED_TABS, 'Parameter filter pesanan admin tidak valid.');

        // Bounded lazy expiry sweep (maks 50 per request) agar latensi list Admin tetap terjaga; backlog besar disapu cron CLI
        $this->orderAutoCancelService->cancelExpiredOrders(50);

        $builder = $this->db->table('orders o')
            ->select('o.*, u.name AS customer_name, u.email AS customer_email, u.phone AS customer_phone')
            ->join('users u', 'u.id = o.user_id', 'left');

        $this->applyTabFilter($builder, $parsed['tab'], 'o.status');
        OrderQuerySupport::applySearchFilter(
            $builder,
            $this->db,
            $parsed['q'],
            ['o.order_code', 'o.tracking_number', 'o.shipping_recipient_name', 'u.name', 'u.email'],
            'o.id',
        );

        $total = $builder->countAllResults(false);
        $rows  = $builder->orderBy('o.created_at', 'DESC')
            ->orderBy('o.id', 'DESC')
            ->limit($parsed['per_page'], ($parsed['page'] - 1) * $parsed['per_page'])
            ->get()
            ->getResultArray();

        $itemsMap = OrderQuerySupport::loadOrderItemsMap($this->db, $rows);
        $items    = array_map(
            static fn (array $row): array => OrderDto::fromRows(
                $row,
                $itemsMap[(int) $row['id']] ?? [],
                OrderQuerySupport::extractCustomerSummary($row),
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
    public function getOrderDetail(int $orderId): array
    {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $row = $this->findOrderWithCustomer($orderId);
        if ($row === null) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $nowUtc = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        if ((string) $row['status'] === 'pending_payment' && OrderQuerySupport::isExpired($row, $nowUtc)) {
            $this->orderPaymentService->expireUnpaidOrderAtomically($orderId, $nowUtc);
            $reloaded = $this->findOrderWithCustomer($orderId);
            if ($reloaded !== null) {
                $row = $reloaded;
            }
        }

        $items = $this->db->table('order_items')
            ->where('order_id', $orderId)
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        return OrderDto::fromRows($row, $items, OrderQuerySupport::extractCustomerSummary($row));
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function updateOrderStatus(int $orderId, array $payload): array
    {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $targetStatusRaw = $payload['status'] ?? null;
        $targetStatus    = is_string($targetStatusRaw) ? trim($targetStatusRaw) : '';
        $errors          = [];

        if (! in_array($targetStatus, self::ALLOWED_TARGET_STATUSES, true)) {
            $errors['status'] = 'Status target harus salah satu dari: ' . implode(', ', self::ALLOWED_TARGET_STATUSES) . '.';
        }

        $hasRawTracking = array_key_exists('tracking_number', $payload) && $payload['tracking_number'] !== null;
        $trackingInput  = $hasRawTracking && is_string($payload['tracking_number'])
            ? trim($payload['tracking_number'])
            : '';

        if ($hasRawTracking && ! is_string($payload['tracking_number'])) {
            $errors['tracking_number'] = 'Nomor resi harus berupa teks.';
        } elseif ($targetStatus !== '' && $targetStatus !== 'shipped' && $trackingInput !== '') {
            $errors['tracking_number'] = 'Nomor resi hanya boleh diisi saat mengubah status ke Dikirim (shipped).';
        } elseif ($targetStatus === 'shipped') {
            if ($trackingInput === '') {
                $errors['tracking_number'] = 'Nomor resi pengiriman wajib diisi saat mengirim pesanan ekspedisi.';
            } elseif (
                mb_strlen($trackingInput, 'UTF-8') < 3
                || mb_strlen($trackingInput, 'UTF-8') > 100
                || preg_match('/^[A-Za-z0-9\-\/_ ]+$/', $trackingInput) !== 1
            ) {
                $errors['tracking_number'] = 'Nomor resi harus 3-100 karakter dan hanya berisi huruf, angka, spasi, -, /, atau _.';
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Data pembaruan status pesanan tidak valid.', 422, $errors);
        }

        $nowSql = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            $locked = $this->db->query('SELECT * FROM orders WHERE id = ? FOR UPDATE', [$orderId])->getRowArray();
            if (! is_array($locked)) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            $currentStatus = (string) $locked['status'];
            $paymentStatus = (string) ($locked['payment_status'] ?? 'unpaid');
            $method        = (string) $locked['fulfillment_method'];

            if ($currentStatus === 'cancel_requested') {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException(
                    'ORDER_CANCELLATION_PENDING',
                    'Pesanan sedang menunggu keputusan pembatalan dari Owner dan tidak dapat diproses.',
                    409,
                );
            }

            $updateData = ['updated_at' => $nowSql];

            if ($targetStatus === 'shipped') {
                if ($currentStatus !== 'processing' || $paymentStatus !== 'paid' || $method !== 'expedition') {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException(
                        'INVALID_ORDER_STATUS_TRANSITION',
                        'Hanya pesanan ekspedisi berstatus Diproses (lunas) yang dapat diubah menjadi Dikirim.',
                        409,
                    );
                }

                $updateData['status']          = 'shipped';
                $updateData['tracking_number'] = $trackingInput;
                $updateData['shipped_at']      = $nowSql;
            } elseif ($targetStatus === 'ready_for_pickup') {
                if ($currentStatus !== 'processing' || $paymentStatus !== 'paid' || $method !== 'pickup') {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException(
                        'INVALID_ORDER_STATUS_TRANSITION',
                        'Hanya pesanan Ambil di Toko berstatus Diproses (lunas) yang dapat diubah menjadi Siap Diambil.',
                        409,
                    );
                }

                $updateData['status'] = 'ready_for_pickup';
            } else {
                // target === 'completed'
                if (! in_array($currentStatus, ['ready_for_pickup', 'shipped'], true) || $paymentStatus !== 'paid') {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException(
                        'INVALID_ORDER_STATUS_TRANSITION',
                        'Pesanan hanya dapat diselesaikan setelah berstatus Siap Diambil atau Dikirim.',
                        409,
                    );
                }

                $updateData['status']       = 'completed';
                $updateData['completed_at'] = ($locked['completed_at'] ?? null) !== null
                    ? (string) $locked['completed_at']
                    : $nowSql;
            }

            $this->db->table('orders')->where('id', $orderId)->update($updateData);

            if ($this->db->transStatus() === false) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memperbarui status pesanan.', 500);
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
            log_message('error', "AdminOrderService::updateOrderStatus failed orderId={$orderId} target={$targetStatus}: {$e->getMessage()}");

            throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memperbarui status pesanan.', 500);
        }

        $updated = $this->findOrderWithCustomer($orderId);
        if ($updated === null) {
            throw new ApiDomainException('ORDER_UPDATE_FAILED', 'Gagal memuat ulang data pesanan setelah pembaruan.', 500);
        }

        $notifEvent = match ($targetStatus) {
            'shipped'          => 'order_shipped',
            'ready_for_pickup' => 'order_ready_for_pickup',
            'completed'        => 'order_completed',
            default            => null,
        };
        if ($notifEvent !== null) {
            $this->notificationService->dispatchOrderEvent($notifEvent, $updated);
        }

        $items = $this->db->table('order_items')->where('order_id', $orderId)->orderBy('id', 'ASC')->get()->getResultArray();

        return OrderDto::fromRows($updated, $items, OrderQuerySupport::extractCustomerSummary($updated));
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
                $builder->where($column, 'processing');
                break;
            case 'cancel_requested':
                $builder->where($column, 'cancel_requested');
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

    /**
     * @return array<string, mixed>|null
     */
    private function findOrderWithCustomer(int $orderId): ?array
    {
        $row = $this->db->table('orders o')
            ->select('o.*, u.name AS customer_name, u.email AS customer_email, u.phone AS customer_phone')
            ->join('users u', 'u.id = o.user_id', 'left')
            ->where('o.id', $orderId)
            ->get()
            ->getRowArray();

        return is_array($row) ? $row : null;
    }
}
