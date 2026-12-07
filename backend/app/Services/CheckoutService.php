<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\OrderDto;
use App\Exceptions\ApiDomainException;
use App\Services\Shipping\ShippingRateGatewayException;
use App\Services\Shipping\ShippingRateGatewayInterface;
use App\Services\Voucher\VoucherService;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class CheckoutService
{
    public const PAYMENT_EXPIRY_SECONDS = 3600; // RULE-6 & DEC-18: seragam 1 jam

    private ShippingRateGatewayInterface $shippingGateway;

    private VoucherService $voucherService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?ShippingRateGatewayInterface $shippingGateway = null,
        ?BaseConnection $db = null,
        ?VoucherService $voucherService = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                  = $db ?? db_connect();
        $this->shippingGateway = $shippingGateway ?? Services::shippingRateGateway();
        $this->db              = $conn;
        $this->voucherService  = $voucherService ?? new VoucherService($conn);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function checkout(int $userId, array $payload): array
    {
        $mode              = (string) ($payload['mode'] ?? '');
        $fulfillmentMethod = (string) ($payload['fulfillment_method'] ?? '');
        $handlingNotes     = isset($payload['handling_notes']) && is_string($payload['handling_notes'])
            ? trim($payload['handling_notes'])
            : null;
        if ($handlingNotes === '') {
            $handlingNotes = null;
        }

        if (! in_array($mode, ['cart', 'buy_now'], true)) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Mode checkout harus cart atau buy_now.', 422);
        }

        if (! in_array($fulfillmentMethod, ['expedition', 'pickup'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Metode pengantaran hanya mendukung expedition atau pickup (COD tidak tersedia).',
                422,
                ['fulfillment_method' => 'Metode pengantaran hanya mendukung expedition atau pickup.'],
            );
        }

        $cartItemIds = [];
        $buyNowPid   = 0;
        $buyNowQty   = 0;

        if ($mode === 'buy_now') {
            $buyNowPid = (int) ($payload['product_id'] ?? 0);
            $buyNowQty = (int) ($payload['quantity'] ?? 0);
            if ($buyNowPid <= 0 || $buyNowQty < 1 || $buyNowQty > CartService::MAX_QUANTITY_PER_ITEM) {
                throw new ApiDomainException('VALIDATION_ERROR', 'product_id dan quantity (1-99) wajib diisi untuk Beli Sekarang.', 422);
            }
        } else {
            $rawIds = $payload['cart_item_ids'] ?? null;
            if (! is_array($rawIds) || $rawIds === []) {
                throw new ApiDomainException('VALIDATION_ERROR', 'Pilih minimal 1 item keranjang untuk checkout.', 422);
            }
            foreach ($rawIds as $id) {
                if (! is_int($id) || $id <= 0) {
                    throw new ApiDomainException('VALIDATION_ERROR', 'cart_item_ids harus berupa bilangan bulat positif.', 422);
                }
                $cartItemIds[] = $id;
            }
            $cartItemIds = array_values(array_unique($cartItemIds));
            sort($cartItemIds);
        }

        $address        = null;
        $courierCode    = null;
        $courierService = null;
        $storeSettings  = $this->db->table('store_settings')->where('id', 1)->get()->getRowArray();

        $shippingCost        = 0;
        $courierName         = null;
        $courierEtd          = null;
        $expectedWeightGrams = null;

        if ($fulfillmentMethod === 'expedition') {
            $addressId = (int) ($payload['address_id'] ?? 0);
            if ($addressId <= 0) {
                throw new ApiDomainException('VALIDATION_ERROR', 'Alamat pengiriman wajib dipilih untuk ekspedisi.', 422);
            }

            $address = $this->db->table('user_addresses')
                ->where('id', $addressId)
                ->where('user_id', $userId)
                ->get()
                ->getRowArray();

            if ($address === null) {
                throw new ApiDomainException('ADDRESS_NOT_FOUND', 'Alamat pengiriman tidak ditemukan.', 404);
            }

            $courierCode    = strtolower(trim((string) ($payload['courier_code'] ?? '')));
            $courierService = trim((string) ($payload['courier_service'] ?? ''));
            if ($courierCode === '' || $courierService === '') {
                throw new ApiDomainException('VALIDATION_ERROR', 'Kurir dan layanan pengiriman wajib dipilih untuk ekspedisi.', 422);
            }

            if ($handlingNotes === null && isset($address['handling_notes']) && is_string($address['handling_notes']) && trim($address['handling_notes']) !== '') {
                $handlingNotes = trim($address['handling_notes']);
            }

            $originId = $storeSettings !== null ? (int) ($storeSettings['origin_subdistrict_id'] ?? 0) : 0;
            if ($originId <= 0) {
                throw new ApiDomainException(
                    'STORE_ORIGIN_UNCONFIGURED',
                    'Lokasi asal pengiriman toko belum dikonfigurasi oleh Owner.',
                    503,
                );
            }

            // Hitung total berat & cek ongkir di luar transaksi agar tidak menahan InnoDB FOR UPDATE lock selama HTTP I/O
            $expectedWeightGrams = $this->computeExpectedWeightGrams($userId, $mode, $cartItemIds, $buyNowPid, $buyNowQty);
            $matchedRate         = $this->verifyExpeditionRate(
                $originId,
                (int) $address['subdistrict_id'],
                $expectedWeightGrams,
                $courierCode,
                $courierService,
            );
            $shippingCost = $matchedRate['cost'];
            $courierName  = $matchedRate['courier_name'];
            $courierEtd   = $matchedRate['etd'];
        }

        $this->db->transBegin();

        try {
            $requestedQuantities = [];

            if ($mode === 'buy_now') {
                $requestedQuantities[$buyNowPid] = $buyNowQty;
            } else {
                // Kunci baris cart_items dengan FOR UPDATE untuk mencegah double-checkout konkuren (TOCTOU)
                $cartPlaceholders = implode(',', array_fill(0, count($cartItemIds), '?'));
                $cartRows         = $this->db->query(
                    "SELECT id, product_id, quantity FROM cart_items WHERE user_id = ? AND id IN ({$cartPlaceholders}) ORDER BY id ASC FOR UPDATE",
                    array_merge([$userId], $cartItemIds),
                )->getResultArray();

                if (count($cartRows) !== count($cartItemIds)) {
                    throw new ApiDomainException('CART_ITEM_NOT_FOUND', 'Sebagian item keranjang tidak ditemukan atau sudah di-checkout.', 404);
                }

                foreach ($cartRows as $row) {
                    $pid                       = (int) $row['product_id'];
                    $qty                       = (int) $row['quantity'];
                    $requestedQuantities[$pid] = ($requestedQuantities[$pid] ?? 0) + $qty;
                }
            }

            ksort($requestedQuantities); // Anti-deadlock: kunci baris products selalu urut ID ASC
            $productIds = array_keys($requestedQuantities);

            $placeholders = implode(',', array_fill(0, count($productIds), '?'));
            $lockedRows   = $this->db->query(
                "SELECT p.id, p.name, p.slug, p.price, p.stock, p.weight_grams, p.butuh_kemasan_protektif, p.is_active, p.deleted_at, c.is_active AS category_is_active " .
                "FROM products p INNER JOIN categories c ON c.id = p.category_id " .
                "WHERE p.id IN ({$placeholders}) ORDER BY p.id ASC FOR UPDATE",
                $productIds,
            )->getResultArray();

            if (count($lockedRows) !== count($productIds)) {
                throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Sebagian produk tidak ditemukan.', 404);
            }

            $primaryImages      = $this->loadPrimaryImages($productIds);
            $protectiveUnitFee  = $storeSettings !== null ? (int) ($storeSettings['protective_packaging_fee'] ?? 0) : 0;
            $subtotal           = 0;
            $totalWeightGrams   = 0;
            $totalProtectiveFee = 0;
            $orderItemSnapshots = [];

            foreach ($lockedRows as $product) {
                $pid = (int) $product['id'];
                $qty = $requestedQuantities[$pid];

                if ((int) $product['is_active'] !== 1 || (int) $product['category_is_active'] !== 1 || $product['deleted_at'] !== null) {
                    throw new ApiDomainException(
                        'PRODUCT_UNAVAILABLE',
                        "Produk '{$product['name']}' sedang tidak tersedia.",
                        409,
                    );
                }

                $currentStock = (int) $product['stock'];
                if ($currentStock < $qty) {
                    throw new ApiDomainException(
                        'INSUFFICIENT_STOCK',
                        "Stok produk '{$product['name']}' tidak mencukupi (tersisa {$currentStock} unit).",
                        409,
                    );
                }

                $unitPrice      = (int) $product['price'];
                $weightGrams    = max(1, (int) $product['weight_grams']);
                $needsPackaging = ((int) $product['butuh_kemasan_protektif'] === 1);
                $lineSubtotal   = $unitPrice * $qty;

                // RULE-4: Kemasan protektif hanya berlaku untuk expedition & item butuh_kemasan_protektif = true
                $feePerUnit       = ($fulfillmentMethod === 'expedition' && $needsPackaging) ? $protectiveUnitFee : 0;
                $linePackagingFee = $feePerUnit * $qty;

                $subtotal           += $lineSubtotal;
                $totalWeightGrams   += $weightGrams * $qty;
                $totalProtectiveFee += $linePackagingFee;

                $orderItemSnapshots[] = [
                    'product_id'              => $pid,
                    'product_name'            => (string) $product['name'],
                    'product_slug'            => (string) $product['slug'],
                    'product_image_url'       => $primaryImages[$pid] ?? null,
                    'unit_price'              => $unitPrice,
                    'weight_grams'            => $weightGrams,
                    'butuh_kemasan_protektif' => $needsPackaging ? 1 : 0,
                    'packaging_fee_per_unit'  => $feePerUnit,
                    'quantity'                => $qty,
                    'line_subtotal'           => $lineSubtotal,
                    'line_packaging_fee'      => $linePackagingFee,
                ];
            }

            if ($fulfillmentMethod === 'expedition' && $expectedWeightGrams !== null && $totalWeightGrams !== $expectedWeightGrams) {
                throw new ApiDomainException(
                    'CHECKOUT_DATA_CHANGED',
                    'Berat atau kuantitas keranjang berubah selama proses checkout. Silakan muat ulang tarif ongkir.',
                    409,
                );
            }

            // Validasi & kunci kuota voucher sebelum mengubah stok products (urutan lock: cart_items -> products -> vouchers)
            $nowUtc         = new DateTimeImmutable('now', new DateTimeZone('UTC'));
            $nowSql         = $nowUtc->format('Y-m-d H:i:s');
            $expiresSql     = $nowUtc->modify('+' . self::PAYMENT_EXPIRY_SECONDS . ' seconds')->format('Y-m-d H:i:s');
            $voucherId      = null;
            $voucherCode    = null;
            $discountAmount = 0;

            $rawVoucherCode = $payload['voucher_code'] ?? null;
            if (is_string($rawVoucherCode) && trim($rawVoucherCode) !== '') {
                $reserved       = $this->voucherService->reserveVoucherForLockedOrder(
                    $rawVoucherCode,
                    $subtotal,
                    $shippingCost + $totalProtectiveFee,
                    $nowUtc,
                );
                $voucherId      = $reserved['voucher_id'];
                $voucherCode    = $reserved['code'];
                $discountAmount = $reserved['discount_amount'];
            }

            // Kurangi stok secara atomik
            foreach ($requestedQuantities as $pid => $qty) {
                $this->db->query(
                    'UPDATE products SET stock = stock - ?, updated_at = ? WHERE id = ? AND stock >= ?',
                    [$qty, $nowSql, $pid, $qty],
                );
                if ($this->db->affectedRows() !== 1) {
                    throw new ApiDomainException('INSUFFICIENT_STOCK', 'Gagal mengunci stok produk.', 409);
                }
            }

            $totalAmount = ($subtotal + $shippingCost + $totalProtectiveFee) - $discountAmount;

            $orderRow = [
                'order_code'                => $this->generateOrderCode($nowUtc),
                'user_id'                   => $userId,
                'fulfillment_method'        => $fulfillmentMethod,
                'status'                    => 'pending_payment',
                'payment_status'            => 'unpaid',
                'refund_status'             => null,
                'subtotal'                  => $subtotal,
                'shipping_cost'             => $shippingCost,
                'protective_packaging_fee'  => $totalProtectiveFee,
                'discount_amount'           => $discountAmount,
                'voucher_code'              => $voucherCode,
                'voucher_id'                => $voucherId,
                'total_amount'              => $totalAmount,
                'total_weight_grams'        => $totalWeightGrams,
                'courier_code'              => $fulfillmentMethod === 'expedition' ? $courierCode : null,
                'courier_name'              => $courierName,
                'courier_service'           => $fulfillmentMethod === 'expedition' ? $courierService : null,
                'courier_etd'               => $courierEtd,
                'tracking_number'           => null,
                'shipping_recipient_name'   => $address['recipient_name'] ?? null,
                'shipping_recipient_phone'  => $address['recipient_phone'] ?? null,
                'shipping_province_id'      => $address !== null ? (int) $address['province_id'] : null,
                'shipping_province_name'    => $address['province_name'] ?? null,
                'shipping_city_id'          => $address !== null ? (int) $address['city_id'] : null,
                'shipping_city_name'        => $address['city_name'] ?? null,
                'shipping_subdistrict_id'   => $address !== null ? (int) $address['subdistrict_id'] : null,
                'shipping_subdistrict_name' => $address['subdistrict_name'] ?? null,
                'shipping_postal_code'      => $address['postal_code'] ?? null,
                'shipping_full_address'     => $address['full_address'] ?? null,
                'handling_notes'            => $handlingNotes,
                'snap_token'                => null,
                'snap_redirect_url'         => null,
                'midtrans_transaction_id'   => null,
                'payment_type'              => null,
                'expires_at'                => $expiresSql,
                'paid_at'                   => null,
                'shipped_at'                => null,
                'completed_at'              => null,
                'cancelled_at'              => null,
                'cancellation_reason'       => null,
                'cancellation_requested_at' => null,
                'cancellation_reviewed_by'  => null,
                'cancellation_reviewed_at'  => null,
                'stock_restored_at'         => null,
                'created_at'                => $nowSql,
                'updated_at'                => $nowSql,
            ];

            $orderId = $this->insertOrderWithRetry($orderRow, $nowUtc);
            $orderRow['id'] = $orderId;

            $insertedItems = [];
            foreach ($orderItemSnapshots as $snap) {
                $snap['order_id']   = $orderId;
                $snap['created_at'] = $nowSql;
                $this->db->table('order_items')->insert($snap);
                $snap['id']      = (int) $this->db->insertID();
                $insertedItems[] = $snap;
            }

            // Hapus hanya item keranjang terpilih bila mode = cart & pastikan affectedRows sesuai
            if ($mode === 'cart' && $cartItemIds !== []) {
                $this->db->table('cart_items')
                    ->where('user_id', $userId)
                    ->whereIn('id', $cartItemIds)
                    ->delete();

                if ($this->db->affectedRows() !== count($cartItemIds)) {
                    throw new ApiDomainException('CART_CHANGED', 'Keranjang berubah selama proses checkout.', 409);
                }
            }

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();
                throw new ApiDomainException('CHECKOUT_FAILED', 'Gagal menyimpan pesanan. Silakan coba lagi.', 500);
            }

            $this->db->transCommit();

            return OrderDto::fromRows($orderRow, $insertedItems);
        } catch (ApiDomainException $e) {
            $this->db->transRollback();
            throw $e;
        } catch (Throwable) {
            $this->db->transRollback();
            throw new ApiDomainException('CHECKOUT_FAILED', 'Terjadi kesalahan saat memproses checkout.', 500);
        }
    }

    /**
     * @param list<int> $cartItemIds
     */
    private function computeExpectedWeightGrams(
        int $userId,
        string $mode,
        array $cartItemIds,
        int $buyNowPid,
        int $buyNowQty,
    ): int {
        if ($mode === 'buy_now') {
            $product = $this->db->table('products p')
                ->select('p.weight_grams, p.is_active, p.deleted_at, c.is_active AS category_is_active')
                ->join('categories c', 'c.id = p.category_id', 'inner')
                ->where('p.id', $buyNowPid)
                ->get()
                ->getRowArray();

            if ($product === null) {
                throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Produk tidak ditemukan.', 404);
            }
            if ((int) $product['is_active'] !== 1 || (int) $product['category_is_active'] !== 1 || $product['deleted_at'] !== null) {
                throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Produk sedang tidak tersedia.', 409);
            }

            return max(1, (int) $product['weight_grams']) * $buyNowQty;
        }

        $rows = $this->db->table('cart_items ci')
            ->select('ci.quantity, p.weight_grams, p.is_active, p.deleted_at, c.is_active AS category_is_active')
            ->join('products p', 'p.id = ci.product_id', 'inner')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('ci.user_id', $userId)
            ->whereIn('ci.id', $cartItemIds)
            ->get()
            ->getResultArray();

        if (count($rows) !== count($cartItemIds)) {
            throw new ApiDomainException('CART_ITEM_NOT_FOUND', 'Sebagian item keranjang tidak ditemukan.', 404);
        }

        $totalWeight = 0;
        foreach ($rows as $row) {
            if ((int) $row['is_active'] !== 1 || (int) $row['category_is_active'] !== 1 || $row['deleted_at'] !== null) {
                throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Sebagian produk di keranjang sedang tidak tersedia.', 409);
            }
            $totalWeight += max(1, (int) $row['weight_grams']) * (int) $row['quantity'];
        }

        return max(1, $totalWeight);
    }

    /**
     * @param array<string, mixed> $orderRow
     */
    private function insertOrderWithRetry(array &$orderRow, DateTimeImmutable $nowUtc): int
    {
        for ($attempt = 0; $attempt < 5; $attempt++) {
            try {
                $this->db->table('orders')->insert($orderRow);

                return (int) $this->db->insertID();
            } catch (Throwable $e) {
                $msg = strtolower($e->getMessage());
                if ($attempt < 4 && (str_contains($msg, 'duplicate') || str_contains($msg, '1062') || str_contains($msg, 'uk_orders_code'))) {
                    $orderRow['order_code'] = $this->generateOrderCode($nowUtc);
                    continue;
                }
                throw $e;
            }
        }

        throw new ApiDomainException('CHECKOUT_FAILED', 'Gagal membuat kode pesanan unik.', 500);
    }

    /**
     * @return array{courier_code: string, courier_name: string, service: string, description: string, cost: int, etd: string}
     */
    private function verifyExpeditionRate(
        int $originSubdistrictId,
        int $destinationSubdistrictId,
        int $weightGrams,
        string $courierCode,
        string $courierService,
    ): array {
        try {
            $rates = $this->shippingGateway->calculateDomesticDistrictRates(
                $originSubdistrictId,
                $destinationSubdistrictId,
                max(1, $weightGrams),
                [$courierCode],
            );
        } catch (ShippingRateGatewayException $e) {
            throw new ApiDomainException('SHIPPING_RATE_UNAVAILABLE', $e->getMessage(), 503);
        }

        foreach ($rates as $rate) {
            if (
                strtolower($rate['courier_code']) === strtolower($courierCode)
                && strcasecmp($rate['service'], $courierService) === 0
            ) {
                return $rate;
            }
        }

        throw new ApiDomainException(
            'INVALID_SHIPPING_SERVICE',
            'Layanan kurir yang dipilih tidak tersedia untuk tujuan ini. Silakan muat ulang ongkir.',
            422,
        );
    }

    private function generateOrderCode(DateTimeImmutable $now): string
    {
        return 'TMJ-' . $now->format('Ymd') . '-' . strtoupper(bin2hex(random_bytes(4)));
    }

    /**
     * @param list<int> $productIds
     *
     * @return array<int, string>
     */
    private function loadPrimaryImages(array $productIds): array
    {
        if ($productIds === []) {
            return [];
        }

        $rows = $this->db->table('product_images')
            ->select('product_id, image_url')
            ->whereIn('product_id', $productIds)
            ->orderBy('is_primary', 'DESC')
            ->orderBy('sort_order', 'ASC')
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $map = [];
        foreach ($rows as $row) {
            $pid = (int) $row['product_id'];
            if (! isset($map[$pid]) && is_string($row['image_url']) && $row['image_url'] !== '') {
                $map[$pid] = $row['image_url'];
            }
        }

        return $map;
    }
}
