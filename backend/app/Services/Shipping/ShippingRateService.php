<?php

declare(strict_types=1);

namespace App\Services\Shipping;

use App\Exceptions\ApiDomainException;
use App\Services\CartService;
use CodeIgniter\Database\BaseConnection;
use Config\Services;

final class ShippingRateService
{
    public const DEFAULT_COURIERS = ['jne', 'jnt', 'sicepat'];

    private ShippingRateGatewayInterface $gateway;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?ShippingRateGatewayInterface $gateway = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn          = $db ?? db_connect();
        $this->gateway = $gateway ?? Services::shippingRateGateway();
        $this->db      = $conn;
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function calculateRatesForUser(int $userId, array $payload): array
    {
        $addressId = (int) ($payload['address_id'] ?? 0);
        $address   = $this->db->table('user_addresses')
            ->where('id', $addressId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if ($address === null) {
            throw new ApiDomainException('ADDRESS_NOT_FOUND', 'Alamat pengiriman tidak ditemukan.', 404);
        }

        $settings = $this->db->table('store_settings')->where('id', 1)->get()->getRowArray();
        $originId = $settings !== null ? (int) ($settings['origin_subdistrict_id'] ?? 0) : 0;
        if ($originId <= 0) {
            throw new ApiDomainException(
                'STORE_ORIGIN_UNCONFIGURED',
                'Lokasi asal pengiriman toko belum dikonfigurasi oleh Owner.',
                503,
            );
        }

        $protectiveUnitFee = $settings !== null ? (int) ($settings['protective_packaging_fee'] ?? 0) : 0;
        $lineItems         = $this->resolveRequestedItems($userId, $payload);

        $totalWeightGrams = 0;
        $protectiveUnits  = 0;

        foreach ($lineItems as $item) {
            $qty              = $item['quantity'];
            $totalWeightGrams += max(1, $item['weight_grams']) * $qty;
            if ($item['butuh_kemasan_protektif']) {
                $protectiveUnits += $qty;
            }
        }

        $couriers = self::DEFAULT_COURIERS;
        if (isset($payload['couriers']) && is_array($payload['couriers']) && $payload['couriers'] !== []) {
            $normalized = [];
            foreach ($payload['couriers'] as $c) {
                if (! is_string($c)) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Daftar kurir wajib berupa array string.',
                        422,
                        ['couriers' => 'Setiap kode kurir harus berupa string.'],
                    );
                }
                $clean = strtolower(trim($c));
                if ($clean !== '') {
                    $normalized[] = $clean;
                }
            }
            if ($normalized !== []) {
                $couriers = array_values(array_unique($normalized));
            }
        }

        $destinationId = (int) $address['subdistrict_id'];
        try {
            $rates = $this->gateway->calculateDomesticDistrictRates(
                $originId,
                $destinationId,
                max(1, $totalWeightGrams),
                $couriers,
            );
        } catch (ShippingRateGatewayException $e) {
            throw new ApiDomainException('SHIPPING_RATE_UNAVAILABLE', $e->getMessage(), 503);
        }

        return [
            'origin_subdistrict_id'           => $originId,
            'destination_subdistrict_id'      => $destinationId,
            'total_weight_grams'              => $totalWeightGrams,
            'protective_packaging_unit_count' => $protectiveUnits,
            'protective_packaging_fee'        => $protectiveUnits * $protectiveUnitFee,
            'rates'                           => $rates,
        ];
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return list<array{product_id: int, quantity: int, weight_grams: int, butuh_kemasan_protektif: bool}>
     */
    private function resolveRequestedItems(int $userId, array $payload): array
    {
        $mode = (string) ($payload['mode'] ?? '');
        if ($mode === 'buy_now') {
            $productId = (int) ($payload['product_id'] ?? 0);
            $quantity  = (int) ($payload['quantity'] ?? 0);
            if ($productId <= 0 || $quantity < 1 || $quantity > CartService::MAX_QUANTITY_PER_ITEM) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'product_id harus positif dan quantity antara 1 sampai 99.',
                    422,
                    ['quantity' => 'Kuantitas harus antara 1 sampai 99.'],
                );
            }

            $product = $this->db->table('products p')
                ->select('p.weight_grams, p.butuh_kemasan_protektif')
                ->join('categories c', 'c.id = p.category_id', 'inner')
                ->where('p.id', $productId)
                ->where('p.deleted_at', null)
                ->where('p.is_active', 1)
                ->where('c.is_active', 1)
                ->get()
                ->getRowArray();

            if ($product === null) {
                throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Produk tidak ditemukan atau tidak aktif.', 404);
            }

            return [[
                'product_id'              => $productId,
                'quantity'                => $quantity,
                'weight_grams'            => (int) $product['weight_grams'],
                'butuh_kemasan_protektif' => (bool) ((int) $product['butuh_kemasan_protektif']),
            ]];
        }

        if ($mode === 'cart') {
            $rawIds = $payload['cart_item_ids'] ?? null;
            if (! is_array($rawIds) || $rawIds === []) {
                throw new ApiDomainException('VALIDATION_ERROR', 'Pilih minimal 1 item keranjang untuk cek ongkir.', 422);
            }

            $cartItemIds = [];
            foreach ($rawIds as $id) {
                if (! is_int($id) || $id <= 0) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Setiap ID item keranjang harus berupa bilangan bulat positif.',
                        422,
                        ['cart_item_ids' => 'cart_item_ids harus berisi bilangan bulat positif.'],
                    );
                }
                $cartItemIds[] = $id;
            }
            $cartItemIds = array_values(array_unique($cartItemIds));

            $rows = $this->db->table('cart_items ci')
                ->select('ci.id, ci.product_id, ci.quantity, p.weight_grams, p.butuh_kemasan_protektif, p.is_active, p.deleted_at, c.is_active AS category_is_active')
                ->join('products p', 'p.id = ci.product_id', 'inner')
                ->join('categories c', 'c.id = p.category_id', 'inner')
                ->where('ci.user_id', $userId)
                ->whereIn('ci.id', $cartItemIds)
                ->get()
                ->getResultArray();

            if (count($rows) !== count($cartItemIds)) {
                throw new ApiDomainException('CART_ITEM_NOT_FOUND', 'Sebagian item keranjang tidak ditemukan.', 404);
            }

            $items = [];
            foreach ($rows as $row) {
                if ((int) $row['is_active'] !== 1 || (int) $row['category_is_active'] !== 1 || $row['deleted_at'] !== null) {
                    throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Sebagian produk di keranjang sudah tidak aktif.', 409);
                }
                $items[] = [
                    'product_id'              => (int) $row['product_id'],
                    'quantity'                => (int) $row['quantity'],
                    'weight_grams'            => (int) $row['weight_grams'],
                    'butuh_kemasan_protektif' => (bool) ((int) $row['butuh_kemasan_protektif']),
                ];
            }

            return $items;
        }

        throw new ApiDomainException('VALIDATION_ERROR', 'Mode checkout harus cart atau buy_now.', 422);
    }
}
