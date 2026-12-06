<?php

declare(strict_types=1);

namespace App\Traits;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

trait ApiControllerSecurityTrait
{
    protected function requireAuthenticatedUser(): AuthenticatedUser
    {
        $user = Services::authContext()->user($this->request);
        if ($user === null) {
            throw new ApiDomainException('UNAUTHORIZED', 'Token autentikasi wajib disertakan.', 401);
        }

        return $user;
    }

    protected function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->removeHeader('Cache-Control')
            ->setHeader('Cache-Control', 'no-store')
            ->setHeader('Pragma', 'no-cache');
    }

    protected function parsePositiveId(string|int $rawId, string $resourceLabel = 'Sumber daya'): int
    {
        if (is_int($rawId)) {
            $id = $rawId;
        } elseif (strlen($rawId) <= 18 && preg_match('/^[1-9]\d*$/', $rawId) === 1) {
            $id = (int) $rawId;
        } else {
            throw new ApiDomainException('NOT_FOUND', "{$resourceLabel} tidak ditemukan.", 404);
        }

        if ($id <= 0) {
            throw new ApiDomainException('NOT_FOUND', "{$resourceLabel} tidak ditemukan.", 404);
        }

        return $id;
    }
}
