<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class DeviceTokenController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function store(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->parseRequiredJsonObjectBody();
        $result  = Services::notificationService()->upsertDeviceToken($user->id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Token perangkat berhasil didaftarkan.',
                200,
                ['self' => '/api/v1/device-tokens'],
            ),
        );
    }

    public function destroy(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->parseRequiredJsonObjectBody();
        $result  = Services::notificationService()->deactivateDeviceToken($user->id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Token perangkat berhasil dinonaktifkan.',
                200,
                ['self' => '/api/v1/device-tokens'],
            ),
        );
    }
}
