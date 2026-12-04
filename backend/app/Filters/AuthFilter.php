<?php

declare(strict_types=1);

namespace App\Filters;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use App\Models\UserModel;
use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AuthFilter implements FilterInterface
{
    /**
     * @param list<string>|null $arguments
     */
    public function before(RequestInterface $request, $arguments = null)
    {
        $authHeader = trim($request->getHeaderLine('Authorization'));
        if ($authHeader === '' || preg_match('/^Bearer\s+(\S+)$/i', $authHeader, $matches) !== 1) {
            return (new ApiDomainException(
                'UNAUTHORIZED',
                'Token autentikasi wajib disertakan.',
                401,
            ))->getResponse();
        }

        try {
            $claims = Services::jwtService()->decodeAccessToken($matches[1]);
        } catch (ApiDomainException $e) {
            return $e->getResponse();
        }

        // 1x Query PK real-time: cek is_active=1 dan token_version (Keputusan B2)
        $userRow = (new UserModel())->find($claims['sub']);
        if (! is_array($userRow) || (int) ($userRow['is_active'] ?? 0) !== 1) {
            return (new ApiDomainException(
                'ACCOUNT_INACTIVE',
                'Akun Anda sedang dinonaktifkan atau tidak tersedia.',
                401,
            ))->getResponse();
        }

        if ((int) ($userRow['token_version'] ?? 1) !== $claims['tv']) {
            return (new ApiDomainException(
                'TOKEN_INVALID',
                'Sesi token Anda sudah tidak berlaku. Silakan login kembali.',
                401,
            ))->getResponse();
        }

        Services::authContext()->set($request, AuthenticatedUser::fromRow($userRow));

        return null;
    }

    /**
     * @param list<string>|null $arguments
     */
    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
        return $response;
    }
}
