<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\CartService;
use App\Services\Voucher\VoucherService;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class CheckoutController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    private const MAX_CART_ITEMS_PER_CHECKOUT = 50;

    public function create(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $raw  = $this->extractJsonObjectPayload();

        $mode = is_string($raw['mode'] ?? null) ? trim($raw['mode']) : '';
        if (! in_array($mode, ['cart', 'buy_now'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Mode checkout harus bernilai cart atau buy_now.',
                422,
                ['mode' => 'Mode checkout harus bernilai cart atau buy_now.'],
            );
        }

        $fulfillment = is_string($raw['fulfillment_method'] ?? null) ? trim($raw['fulfillment_method']) : '';
        if (! in_array($fulfillment, ['expedition', 'pickup'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Metode pengantaran hanya mendukung expedition atau pickup (COD tidak tersedia).',
                422,
                ['fulfillment_method' => 'Metode pengantaran hanya mendukung expedition atau pickup.'],
            );
        }

        $handlingNotes = null;
        if (array_key_exists('handling_notes', $raw) && $raw['handling_notes'] !== null) {
            if (! is_string($raw['handling_notes'])) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Catatan penanganan harus berupa teks.',
                    422,
                    ['handling_notes' => 'Catatan penanganan harus berupa teks atau null.'],
                );
            }
            $trimmed       = trim($raw['handling_notes']);
            $handlingNotes = $trimmed === '' ? null : $trimmed;
            if ($handlingNotes !== null && mb_strlen($handlingNotes) > 255) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Catatan penanganan maksimal 255 karakter.',
                    422,
                    ['handling_notes' => 'Catatan penanganan maksimal 255 karakter.'],
                );
            }
        }

        if (array_key_exists('voucher_codes', $raw)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Hanya maksimal 1 kode voucher yang dapat digunakan dalam 1 transaksi (non-stackable).',
                422,
                ['voucher_code' => 'Voucher tidak dapat digabungkan (non-stackable).'],
            );
        }

        $voucherCode = null;
        if (array_key_exists('voucher_code', $raw) && $raw['voucher_code'] !== null) {
            if (! is_string($raw['voucher_code'])) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Hanya maksimal 1 kode voucher berbentuk teks yang dapat digunakan.',
                    422,
                    ['voucher_code' => 'voucher_code harus berupa string tunggal atau null.'],
                );
            }
            $trimmedVoucher = trim($raw['voucher_code']);
            if ($trimmedVoucher !== '') {
                $voucherCode = Services::voucherService()->normalizeAndValidateCode($trimmedVoucher);
            }
        }

        $payload = [
            'mode'               => $mode,
            'fulfillment_method' => $fulfillment,
            'handling_notes'     => $handlingNotes,
            'voucher_code'       => $voucherCode,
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

        if ($fulfillment === 'expedition') {
            $addressId      = $raw['address_id'] ?? null;
            $courierCode    = is_string($raw['courier_code'] ?? null) ? trim($raw['courier_code']) : '';
            $courierService = is_string($raw['courier_service'] ?? null) ? trim($raw['courier_service']) : '';

            if (! is_int($addressId) || $addressId <= 0) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Alamat pengiriman wajib dipilih untuk ekspedisi.',
                    422,
                    ['address_id' => 'address_id wajib dipilih untuk ekspedisi.'],
                );
            }
            if ($courierCode === '' || $courierService === '') {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kurir dan layanan pengiriman wajib dipilih.',
                    422,
                    ['courier_code' => 'courier_code dan courier_service wajib diisi.'],
                );
            }

            $payload['address_id']      = $addressId;
            $payload['courier_code']    = $courierCode;
            $payload['courier_service'] = $courierService;
        }

        $data = Services::checkoutService()->checkout($user->id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Pesanan berhasil dibuat. Silakan selesaikan pembayaran dalam 1 jam.', 201, ['self' => '/api/v1/checkout']),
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
}
