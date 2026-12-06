<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class MidtransWebhookController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    public function handle(): ResponseInterface
    {
        $raw   = $this->extractJsonObjectPayload();
        $order = Services::midtransWebhookService()->handleNotification($raw);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($order, 'Notifikasi webhook Midtrans berhasil diproses.', 200, [
                'self' => '/api/v1/webhooks/midtrans',
            ]),
        );
    }
}
