<?php

declare(strict_types=1);

namespace App\Filters;

use App\Exceptions\ApiDomainException;
use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class RoleFilter implements FilterInterface
{
    /**
     * @param list<string>|null $arguments Daftar peran yang diizinkan (mis. ['owner'] atau ['staff', 'owner'])
     */
    public function before(RequestInterface $request, $arguments = null)
    {
        $user = Services::authContext()->user($request);
        if ($user === null) {
            return (new ApiDomainException(
                'UNAUTHORIZED',
                'Token autentikasi wajib disertakan.',
                401,
            ))->getResponse();
        }

        $allowedRoles = is_array($arguments)
            ? array_values(array_filter(array_map(
                static fn (string $role): string => strtolower(trim($role)),
                $arguments,
            )))
            : [];

        if ($allowedRoles === [] || ! in_array($user->role, $allowedRoles, true)) {
            return (new ApiDomainException(
                'FORBIDDEN',
                'Anda tidak memiliki izin untuk mengakses sumber daya ini.',
                403,
            ))->getResponse();
        }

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
