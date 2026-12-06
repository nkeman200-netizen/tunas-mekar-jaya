<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use App\Validation\ProfileValidationRules;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class ProfileController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    public function show(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::profileService()->getProfile($user);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Profil pengguna berhasil dimuat.', 200, ['self' => '/api/v1/profile']),
        );
    }

    public function update(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(ProfileValidationRules::update(), [
            'trimStrings'     => ['name'],
            'nullableStrings' => ['phone'],
        ]);

        $data = Services::profileService()->updateProfile($user, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Profil pengguna berhasil diperbarui.', 200, ['self' => '/api/v1/profile']),
        );
    }
}
