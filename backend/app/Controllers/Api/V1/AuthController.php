<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use App\Validation\AuthValidationRules;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AuthController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    public function register(): ResponseInterface
    {
        $payload = $this->validatedJsonPayload(AuthValidationRules::register(), [
            'trimStrings'     => ['name', 'email'],
            'rawStrings'      => ['password'],
            'nullableStrings' => ['phone'],
        ]);
        $data = Services::authService()->register($payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Registrasi berhasil.', 201, ['self' => '/api/v1/auth/register']),
        );
    }

    public function login(): ResponseInterface
    {
        $payload = $this->validatedJsonPayload(AuthValidationRules::login(), [
            'trimStrings' => ['email'],
            'rawStrings'  => ['password'],
        ]);
        $data = Services::authService()->login((string) $payload['email'], (string) $payload['password']);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Login berhasil.', 200, ['self' => '/api/v1/auth/login']),
        );
    }

    public function refresh(): ResponseInterface
    {
        $payload = $this->validatedJsonPayload(AuthValidationRules::refreshToken(), [
            'rawStrings' => ['refresh_token'],
        ]);
        $data = Services::authService()->refresh((string) $payload['refresh_token']);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Token berhasil diperbarui.', 200, ['self' => '/api/v1/auth/refresh']),
        );
    }

    public function forgotPassword(): ResponseInterface
    {
        $payload = $this->validatedJsonPayload(AuthValidationRules::forgotPassword(), [
            'trimStrings' => ['email'],
        ]);
        Services::passwordResetService()->forgotPassword((string) $payload['email']);

        return $this->respondSuccess(
            null,
            'Jika email terdaftar dan aktif, kode OTP reset kata sandi telah dikirimkan.',
            200,
            ['self' => '/api/v1/auth/forgot-password'],
        );
    }

    public function resetPassword(): ResponseInterface
    {
        $payload = $this->validatedJsonPayload(AuthValidationRules::resetPassword(), [
            'trimStrings' => ['email'],
            'rawStrings'  => ['otp', 'new_password'],
        ]);
        Services::passwordResetService()->resetPassword(
            (string) $payload['email'],
            (string) $payload['otp'],
            (string) $payload['new_password'],
        );

        return $this->respondSuccess(
            null,
            'Kata sandi berhasil diatur ulang. Silakan login kembali dengan kata sandi baru Anda.',
            200,
            ['self' => '/api/v1/auth/reset-password'],
        );
    }

    public function me(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($user->toPublicArray(), 'Profil pengguna aktif.', 200, ['self' => '/api/v1/auth/me']),
        );
    }

    public function logout(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(AuthValidationRules::refreshToken(), [
            'rawStrings' => ['refresh_token'],
        ]);

        Services::authService()->logout($user, (string) $payload['refresh_token']);

        return $this->respondSuccess(null, 'Logout berhasil.', 200, ['self' => '/api/v1/auth/logout']);
    }

    public function changePassword(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(AuthValidationRules::changePassword(), [
            'rawStrings' => ['current_password', 'new_password'],
        ]);
        $data = Services::authService()->changePassword(
            $user,
            (string) $payload['current_password'],
            (string) $payload['new_password'],
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Kata sandi berhasil diperbarui.', 200, ['self' => '/api/v1/auth/password']),
        );
    }
}
