<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\Support\HttpRequestSupport;
use App\Services\Voucher\VoucherService;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class CheckoutVoucherController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function validateCode(): ResponseInterface
    {
        $this->requireAuthenticatedUser();
        $payload = HttpRequestSupport::decodeJsonObjectBody((string) $this->request->getBody());

        if (array_key_exists('voucher_codes', $payload)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Hanya maksimal 1 kode voucher yang dapat diterapkan dalam 1 transaksi (non-stackable).',
                422,
                ['code' => 'Voucher tidak dapat digabungkan (non-stackable).'],
            );
        }

        $rawCode = $payload['code'] ?? null;
        if (! is_string($rawCode) || trim($rawCode) === '') {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Kode voucher wajib diisi.',
                422,
                ['code' => 'Kode voucher wajib diisi.'],
            );
        }

        $subtotal = $payload['subtotal'] ?? null;
        if (! is_int($subtotal) || $subtotal < 1 || $subtotal > VoucherService::MAX_AMOUNT_IDR) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Subtotal belanja wajib berupa bilangan bulat antara Rp 1 hingga Rp 1.000.000.000.',
                422,
                ['subtotal' => 'Subtotal produk wajib bilangan bulat 1..1000000000.'],
            );
        }

        $shippingCost = $payload['shipping_cost'] ?? 0;
        if (! is_int($shippingCost) || $shippingCost < 0 || $shippingCost > VoucherService::MAX_AMOUNT_IDR) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Ongkos kirim tidak valid atau melebihi batas maksimum.',
                422,
                ['shipping_cost' => 'shipping_cost wajib bilangan bulat 0..1000000000.'],
            );
        }

        $packagingFee = $payload['protective_packaging_fee'] ?? 0;
        if (! is_int($packagingFee) || $packagingFee < 0 || $packagingFee > VoucherService::MAX_AMOUNT_IDR) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Biaya kemasan protektif tidak valid atau melebihi batas maksimum.',
                422,
                ['protective_packaging_fee' => 'protective_packaging_fee wajib bilangan bulat 0..1000000000.'],
            );
        }

        $result = Services::voucherService()->validateForCheckout(
            $rawCode,
            $subtotal,
            $shippingCost + $packagingFee,
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Kode voucher valid dan siap diterapkan.',
                200,
                ['self' => '/api/v1/checkout/validate-voucher'],
            ),
        );
    }
}
