<?php

declare(strict_types=1);

namespace App\Filters;

use CodeIgniter\Filters\Cors;
use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

/**
 * Pembungkus Cors bawaan CI4 khusus path `api/*` agar dapat dipasang di `$required`
 * sehingga respons 404 pada API tidak pernah mem-bypass header CORS.
 */
final class ApiCorsFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        if (! $this->isApiRequest($request)) {
            return null;
        }

        return (new Cors())->before($request, $arguments);
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
        if (! $this->isApiRequest($request)) {
            return $response;
        }

        return (new Cors())->after($request, $response, $arguments);
    }

    private function isApiRequest(RequestInterface $request): bool
    {
        $path = preg_replace('#^index\.php/#', '', ltrim($request->getUri()->getPath(), '/')) ?? '';

        return str_starts_with($path, 'api/');
    }
}
