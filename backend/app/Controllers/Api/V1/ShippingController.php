<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\CartService;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class ShippingController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    private const MAX_CART_ITEMS_PER_CHECKOUT = 50;

    public function rates(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $raw  = $this->extractJsonObjectPayload();

        $addressId = $raw['address_id'] ?? null;
        if (! is_int($addressId) || $addressId <= 0) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Alamat pengiriman wajib dipilih.',
                422,
                ['address_id' => 'address_id wajib berupa bilangan bulat positif.'],
            );
        }

        $mode = is_string($raw['mode'] ?? null) ? trim($raw['mode']) : '';
        if (! in_array($mode, ['cart', 'buy_now'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Mode harus bernilai cart atau buy_now.',
                422,
                ['mode' => 'Mode harus bernilai cart atau buy_now.'],
            );
        }

        $payload = [
            'address_id' => $addressId,
            'mode'       => $mode,
        ];

        if ($mode === 'cart') {
            $payload['cart_item_ids'] = $this->validateCartItemIds($raw['cart_item_ids'] ?? null);
        } else {
            $productId = $raw['product_id'] ?? null;
            $quantity  = $raw['quantity'] ?? null;
            if (
                ! is_int($productId)
                || $productId <= 0
                || ! is_int($quantity)
                || $quantity < 1
                || $quantity > CartService::MAX_QUANTITY_PER_ITEM
            ) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'product_id harus positif dan quantity antara 1 sampai 99.',
                    422,
                    ['quantity' => 'product_id harus positif dan quantity antara 1 sampai 99.'],
                );
            }
            $payload['product_id'] = $productId;
            $payload['quantity']   = $quantity;
        }

        if (array_key_exists('couriers', $raw) && $raw['couriers'] !== null) {
            $payload['couriers'] = $this->validateCouriers($raw['couriers']);
        }

        $data = Services::shippingRateService()->calculateRatesForUser($user->id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Tarif ongkos kirim berhasil dimuat.', 200, ['self' => '/api/v1/shipping/rates']),
        );
    }

    /**
     * @return list<int>
     */
    private function validateCartItemIds(mixed $ids): array
    {
        if (! is_array($ids) || $ids === [] || count($ids) > self::MAX_CART_ITEMS_PER_CHECKOUT) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Pilih antara 1 sampai 50 item keranjang.',
                422,
                ['cart_item_ids' => 'cart_item_ids wajib berisi 1 sampai 50 bilangan bulat positif.'],
            );
        }

        $validated = [];
        foreach ($ids as $id) {
            if (! is_int($id) || $id <= 0) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Setiap ID item keranjang harus berupa bilangan bulat positif.',
                    422,
                    ['cart_item_ids' => 'Setiap ID item keranjang wajib berupa bilangan bulat positif.'],
                );
            }
            $validated[] = $id;
        }

        return array_values(array_unique($validated));
    }

    /**
     * @return list<string>
     */
    private function validateCouriers(mixed $couriers): array
    {
        if (! is_array($couriers) || count($couriers) > 10) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Daftar kurir harus berupa array string maksimal 10 kode.',
                422,
                ['couriers' => 'Daftar kurir harus berupa array string maksimal 10 kode.'],
            );
        }

        $validated = [];
        foreach ($couriers as $c) {
            if (! is_string($c)) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Setiap kode kurir wajib berupa teks.',
                    422,
                    ['couriers' => 'Setiap kode kurir wajib berupa teks.'],
                );
            }
            $clean = strtolower(trim($c));
            if ($clean === '' || ! preg_match('/^[a-z0-9_-]{2,20}$/', $clean)) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Format kode kurir tidak valid.',
                    422,
                    ['couriers' => 'Kode kurir hanya boleh huruf, angka, _ atau - (2-20 karakter).'],
                );
            }
            $validated[] = $clean;
        }

        return array_values(array_unique($validated));
    }
}
