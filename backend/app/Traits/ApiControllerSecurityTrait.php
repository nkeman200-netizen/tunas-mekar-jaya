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
}
