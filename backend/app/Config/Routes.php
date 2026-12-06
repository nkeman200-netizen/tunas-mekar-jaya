<?php

declare(strict_types=1);

use App\Controllers\Api\V1\AddressController;
use App\Controllers\Api\V1\AuthController;
use App\Controllers\Api\V1\HealthController;
use App\Controllers\Api\V1\ProfileController;
use App\Controllers\Api\V1\RegionController;
use App\Controllers\Api\V1\StoreHelpController;
use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */
$routes->get('/', 'Home::index');

$routes->group('api/v1', static function (RouteCollection $routes): void {
    $routes->get('health', [HealthController::class, 'index']);

    $routes->group('auth', static function (RouteCollection $routes): void {
        $routes->post('register', [AuthController::class, 'register'], ['filter' => 'ratelimit:10,60,auth_register']);
        $routes->post('login', [AuthController::class, 'login'], ['filter' => 'ratelimit:15,60,auth_login']);
        $routes->post('refresh', [AuthController::class, 'refresh'], ['filter' => 'ratelimit:30,60,auth_refresh']);
        $routes->post('forgot-password', [AuthController::class, 'forgotPassword'], ['filter' => 'ratelimit:10,60,auth_forgot']);
        $routes->post('reset-password', [AuthController::class, 'resetPassword'], ['filter' => 'ratelimit:15,60,auth_reset']);

        $routes->get('me', [AuthController::class, 'me'], ['filter' => 'auth']);
        $routes->post('logout', [AuthController::class, 'logout'], ['filter' => 'auth']);
        $routes->put('password', [AuthController::class, 'changePassword'], ['filter' => ['auth', 'ratelimit:10,60,auth_password']]);
    });

    $routes->get('profile', [ProfileController::class, 'show'], ['filter' => 'auth']);
    $routes->put('profile', [ProfileController::class, 'update'], ['filter' => 'auth']);

    $routes->group('regions', ['filter' => 'auth'], static function (RouteCollection $routes): void {
        $routes->get('provinces', [RegionController::class, 'provinces']);
        $routes->get('cities', [RegionController::class, 'cities']);
        $routes->get('subdistricts', [RegionController::class, 'subdistricts']);
    });

    $addressFilter = ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,addresses_api']];
    $routes->get('addresses', [AddressController::class, 'index'], $addressFilter);
    $routes->post('addresses', [AddressController::class, 'create'], $addressFilter);
    $routes->get('addresses/(:num)', [AddressController::class, 'show'], $addressFilter);
    $routes->put('addresses/(:num)', [AddressController::class, 'update'], $addressFilter);
    $routes->delete('addresses/(:num)', [AddressController::class, 'delete'], $addressFilter);
    $routes->patch('addresses/(:num)/default', [AddressController::class, 'setDefault'], $addressFilter);

    $routes->get('store/help', [StoreHelpController::class, 'index']);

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
