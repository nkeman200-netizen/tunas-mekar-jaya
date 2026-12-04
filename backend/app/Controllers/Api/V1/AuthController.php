<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use App\Traits\ApiResponseTrait;
use App\Validation\AuthValidationRules;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AuthController extends BaseController
{
    use ApiResponseTrait;

    public function register(): ResponseInterface
    {
        $payload = $this->validatedPayload(AuthValidationRules::register());
        $data    = Services::authService()->register($payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Registrasi berhasil.', 201, ['self' => '/api/v1/auth/register']),
        );
    }

    public function login(): ResponseInterface
    {
        $payload = $this->validatedPayload(AuthValidationRules::login());
        $data    = Services::authService()->login((string) $payload['email'], (string) $payload['password']);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Login berhasil.', 200, ['self' => '/api/v1/auth/login']),
        );
    }

    public function refresh(): ResponseInterface
    {
        $payload = $this->validatedPayload(AuthValidationRules::refreshToken());
        $data    = Services::authService()->refresh((string) $payload['refresh_token']);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Token berhasil diperbarui.', 200, ['self' => '/api/v1/auth/refresh']),
        );
    }

    public function forgotPassword(): ResponseInterface
    {
        $payload = $this->validatedPayload(AuthValidationRules::forgotPassword());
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
        $payload = $this->validatedPayload(AuthValidationRules::resetPassword());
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
        $payload = $this->validatedPayload(AuthValidationRules::refreshToken());

        Services::authService()->logout($user, (string) $payload['refresh_token']);

        return $this->respondSuccess(null, 'Logout berhasil.', 200, ['self' => '/api/v1/auth/logout']);
    }

    public function changePassword(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedPayload(AuthValidationRules::changePassword());
        $data    = Services::authService()->changePassword(
            $user,
            (string) $payload['current_password'],
            (string) $payload['new_password'],
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Kata sandi berhasil diperbarui.', 200, ['self' => '/api/v1/auth/password']),
        );
    }

    /**
     * @param array<string, list<string>> $rules
     *
     * @return array<string, mixed>
     */
    private function validatedPayload(array $rules): array
    {
        $payload = $this->extractJsonPayload();

        // Trim input string email & name sebelum validasi agar spasi pinggir tidak mem-bypass min_length
        if (isset($payload['email']) && is_string($payload['email'])) {
            $payload['email'] = trim($payload['email']);
        }
        if (isset($payload['name']) && is_string($payload['name'])) {
            $payload['name'] = trim($payload['name']);
        }

        // Guard eksplisit anti-bypass permit_empty CI4 (CI4 menganggap [] dan false sebagai "empty" lalu melewati rule string)
        if (array_key_exists('phone', $rules) && array_key_exists('phone', $payload) && $payload['phone'] !== null && ! is_string($payload['phone'])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['phone' => 'Nomor telepon harus berupa string.'],
            );
        }

        $validation = Services::validation(null, false);
        $validation->setRules($rules);

        if (! $validation->run($payload)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                $validation->getErrors(),
            );
        }

        return $payload;
    }

    /**
     * @return array<string, mixed>
     */
    private function extractJsonPayload(): array
    {
        try {
            $decoded = $this->request->getJSON(true);
        } catch (HTTPException) {
            throw new ApiDomainException('BAD_REQUEST', 'Body JSON tidak valid.', 400);
        }

        if (! is_array($decoded) || (array_is_list($decoded) && $decoded !== [])) {
            throw new ApiDomainException('BAD_REQUEST', 'Body permintaan wajib berupa objek JSON.', 400);
        }

        /** @var array<string, mixed> $decoded */
        return $decoded;
    }

    private function requireAuthenticatedUser(): AuthenticatedUser
    {
        $user = Services::authContext()->user($this->request);
        if ($user === null) {
            throw new ApiDomainException('UNAUTHORIZED', 'Token autentikasi wajib disertakan.', 401);
        }

        return $user;
    }

    private function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->removeHeader('Cache-Control')
            ->setHeader('Cache-Control', 'no-store')
            ->setHeader('Pragma', 'no-cache');
    }
}
