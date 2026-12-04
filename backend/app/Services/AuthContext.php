<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\AuthenticatedUser;
use CodeIgniter\HTTP\RequestInterface;
use WeakMap;

final class AuthContext
{
    /** @var WeakMap<RequestInterface, AuthenticatedUser> */
    private WeakMap $usersByRequest;

    public function __construct()
    {
        /** @var WeakMap<RequestInterface, AuthenticatedUser> $map */
        $map                  = new WeakMap();
        $this->usersByRequest = $map;
    }

    public function set(RequestInterface $request, AuthenticatedUser $user): void
    {
        $this->usersByRequest[$request] = $user;
    }

    public function user(RequestInterface $request): ?AuthenticatedUser
    {
        return $this->usersByRequest[$request] ?? null;
    }
}
