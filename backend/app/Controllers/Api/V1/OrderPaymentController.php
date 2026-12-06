<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class OrderPaymentController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function show(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = (int) $id;
        $order   = Services::orderPaymentService()->getOrderForCustomer($user->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($order, 'Detail pesanan berhasil diambil.', 200, ['self' => "/api/v1/orders/{$orderId}"]),
        );
    }

    public function paymentToken(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = (int) $id;
        $result  = Services::orderPaymentService()->createOrGetSnapToken($user->id, $orderId);

        $message = $result['reused']
            ? 'Token pembayaran Midtrans Snap aktif berhasil diambil.'
            : 'Token pembayaran Midtrans Snap berhasil dibuat.';

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result['order'],
                $message,
                200,
                ['self' => "/api/v1/orders/{$orderId}/payment-token"],
                [
                    'reused'            => $result['reused'],
                    'midtrans_order_id' => $result['midtrans_order_id'],
                    'payment_attempt'   => $result['payment_attempt'],
                ],
            ),
        );
    }

    public function syncPaymentStatus(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $orderId = (int) $id;
        $result  = Services::orderPaymentService()->syncPaymentStatus($user->id, $orderId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result['order'],
                'Status pembayaran pesanan berhasil disinkronkan.',
                200,
                ['self' => "/api/v1/orders/{$orderId}/payment-status/sync"],
                ['gateway_synced' => $result['gateway_synced']],
            ),
        );
    }
}
