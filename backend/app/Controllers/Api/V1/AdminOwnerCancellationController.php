<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\AdminJsonRequestTrait;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminOwnerCancellationController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use AdminJsonRequestTrait;

    public function index(): ResponseInterface
    {
        $this->requireAuthenticatedUser();
        $query  = $this->request->getGet();
        $result = Services::orderCancellationService()->listOwnerCancellations(
            is_array($query) ? $query : [],
        );

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar pengajuan pembatalan dan refund berhasil diambil.',
                ['self' => '/api/v1/admin/owner/cancellations'],
            ),
        );
    }

    public function approve(int|string $id): ResponseInterface
    {
        $owner   = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $this->parseOptionalJsonObjectBody();
        $order = Services::orderCancellationService()->approveCancellation($owner->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Pengajuan pembatalan disetujui. Stok telah dikembalikan dan refund siap diproses.',
                200,
                ['self' => "/api/v1/admin/owner/cancellations/{$orderId}/approve"],
            ),
        );
    }

    public function reject(int|string $id): ResponseInterface
    {
        $owner   = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $this->parseOptionalJsonObjectBody();
        $order = Services::orderCancellationService()->rejectCancellation($owner->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Pengajuan pembatalan ditolak. Pesanan dikembalikan ke status diproses toko.',
                200,
                ['self' => "/api/v1/admin/owner/cancellations/{$orderId}/reject"],
            ),
        );
    }

    public function updateRefund(int|string $id): ResponseInterface
    {
        $owner   = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $payload = $this->parseJsonObjectBody();
        $order   = Services::orderCancellationService()->updateRefundStatus($owner->id, $orderId, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Status refund berhasil diperbarui menjadi selesai.',
                200,
                ['self' => "/api/v1/admin/owner/cancellations/{$orderId}/refund"],
            ),
        );
    }
}
