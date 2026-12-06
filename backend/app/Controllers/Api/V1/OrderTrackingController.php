<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class OrderTrackingController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function index(): ResponseInterface
    {
        $user   = $this->requireAuthenticatedUser();
        $query  = $this->request->getGet();
        $result = Services::orderTrackingService()->listCustomerOrders(
            $user->id,
            is_array($query) ? $query : [],
        );

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar pesanan Anda berhasil diambil.',
                ['self' => '/api/v1/orders'],
            ),
        );
    }

    public function confirmReceived(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $order   = Services::orderTrackingService()->confirmReceived($user->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Terima kasih! Pesanan Anda telah dikonfirmasi selesai diterima.',
                200,
                ['self' => "/api/v1/orders/{$orderId}/confirm-received"],
            ),
        );
    }

    public function buyAgain(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $result  = Services::orderTrackingService()->buyAgain($user->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Produk yang masih tersedia berhasil ditambahkan kembali ke keranjang.',
                200,
                ['self' => "/api/v1/orders/{$orderId}/buy-again"],
            ),
        );
    }

    public function cancel(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = $this->parsePositiveId($id, 'Pesanan');
        $payload = $this->parseOptionalJsonObjectBody();
        $order   = Services::orderCancellationService()->cancelCustomerOrder($user->id, $orderId, $payload);

        $message = ($order['status'] ?? null) === 'cancel_requested'
            ? 'Pengajuan pembatalan berhasil dikirim dan menunggu persetujuan Pemilik Toko.'
            : 'Pesanan berhasil dibatalkan dan stok produk telah dikembalikan.';

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                $message,
                200,
                ['self' => "/api/v1/orders/{$orderId}/cancel"],
            ),
        );
    }
}
