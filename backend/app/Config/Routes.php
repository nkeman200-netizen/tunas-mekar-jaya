<?php

declare(strict_types=1);

use App\Controllers\Api\V1\HealthController;
use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */
$routes->get('/', 'Home::index');

$routes->group('api/v1', static function (RouteCollection $routes): void {
    $routes->get('health', [HealthController::class, 'index']);
    $routes->options('(:any)', static fn () => service('response')->setStatusCode(204));
});

$routes->set404Override(static function (): string {
    $request = service('request');
    $path    = preg_replace('#^index\.php/#', '', ltrim($request->getUri()->getPath(), '/')) ?? '';

    if (str_starts_with($path, 'api/')) {
        service('response')
            ->setStatusCode(404)
            ->setContentType('application/json', 'UTF-8');

        return (string) json_encode([
            'status'  => 'error',
            'code'    => 'NOT_FOUND',
            'message' => 'Sumber daya yang diminta tidak ditemukan.',
            'errors'  => null,
        ], JSON_THROW_ON_ERROR);
    }

    return view('errors/html/error_404', ['message' => 'Halaman tidak ditemukan.']);
});
