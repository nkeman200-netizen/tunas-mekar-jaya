<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\AdminJsonRequestTrait;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminOrderController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use AdminJsonRequestTrait;

    public function index(): ResponseInterface
    {
        $query  = $this->request->getGet();
        $result = Services::adminOrderService()->listOrders(
            is_array($query) ? $query : [],
        );

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar pesanan masuk berhasil diambil.',
                ['self' => '/api/v1/admin/orders'],
            ),
        );
    }

    public function show(int|string $id): ResponseInterface
    {
        $orderId = $this->parsePositivePathId($id, 'Pesanan');
        $order   = Services::adminOrderService()->getOrderDetail($orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Detail pesanan admin berhasil diambil.',
                200,
                ['self' => "/api/v1/admin/orders/{$orderId}"],
            ),
        );
    }

    public function updateStatus(int|string $id): ResponseInterface
    {
        $orderId = $this->parsePositivePathId($id, 'Pesanan');
        $payload = $this->parseJsonObjectBody();
        $order   = Services::adminOrderService()->updateOrderStatus($orderId, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $order,
                'Status pesanan berhasil diperbarui.',
                200,
                ['self' => "/api/v1/admin/orders/{$orderId}/status"],
            ),
        );
    }
}
