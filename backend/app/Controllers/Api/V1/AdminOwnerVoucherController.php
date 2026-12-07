<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\Support\HttpRequestSupport;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminOwnerVoucherController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function index(): ResponseInterface
    {
        $result = Services::voucherService()->listOwnerVouchers([
            'page'     => $this->request->getGet('page'),
            'per_page' => $this->request->getGet('per_page'),
            'status'   => $this->request->getGet('status'),
            'q'        => $this->request->getGet('q'),
        ]);

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar voucher diskon berhasil diambil.',
                ['self' => '/api/v1/admin/owner/vouchers'],
            ),
        );
    }

    public function create(): ResponseInterface
    {
        $ownerId = $this->requireAuthenticatedUser()->id;
        $payload = HttpRequestSupport::decodeJsonObjectBody((string) $this->request->getBody());
        $created = Services::voucherService()->createVoucher($ownerId, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $created,
                'Voucher diskon berhasil dibuat.',
                201,
                ['self' => '/api/v1/admin/owner/vouchers/' . $created['id']],
            ),
        );
    }

    public function update(string $id): ResponseInterface
    {
        $voucherId = HttpRequestSupport::parsePositiveId($id, 'Voucher');
        $payload   = HttpRequestSupport::decodeJsonObjectBody((string) $this->request->getBody());
        $updated   = Services::voucherService()->updateVoucher($voucherId, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $updated,
                'Voucher diskon berhasil diperbarui.',
                200,
                ['self' => "/api/v1/admin/owner/vouchers/{$voucherId}"],
            ),
        );
    }

    public function toggle(string $id): ResponseInterface
    {
        $voucherId = HttpRequestSupport::parsePositiveId($id, 'Voucher');
        $payload   = HttpRequestSupport::decodeJsonObjectBody((string) $this->request->getBody(), true);

        $targetActive = null;
        if (array_key_exists('is_active', $payload)) {
            if (! is_bool($payload['is_active'])) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Field is_active wajib berupa boolean (true/false).',
                    422,
                    ['is_active' => 'Field is_active wajib bernilai boolean true atau false.'],
                );
            }
            $targetActive = $payload['is_active'];
        }

        $updated = Services::voucherService()->toggleVoucher($voucherId, $targetActive);
        $message = $updated['is_active']
            ? 'Voucher diskon berhasil diaktifkan.'
            : 'Voucher diskon berhasil dinonaktifkan.';

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $updated,
                $message,
                200,
                ['self' => "/api/v1/admin/owner/vouchers/{$voucherId}/toggle"],
            ),
        );
    }
}
