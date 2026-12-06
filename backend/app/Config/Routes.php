<?php

declare(strict_types=1);

use App\Controllers\Api\V1\AdminDashboardController;
use App\Controllers\Api\V1\AdminStaffController;
use App\Controllers\Api\V1\AdminStoreSettingsController;
use App\Controllers\Api\V1\AuthController;
use App\Controllers\Api\V1\HealthController;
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

    $routes->group('admin', static function (RouteCollection $routes): void {
        $routes->get('dashboard', [AdminDashboardController::class, 'index'], ['filter' => ['auth', 'role:staff,owner']]);

        $routes->get('store-settings', [AdminStoreSettingsController::class, 'show'], ['filter' => ['auth', 'role:owner']]);
        $routes->put('store-settings', [AdminStoreSettingsController::class, 'update'], ['filter' => ['auth', 'role:owner', 'ratelimit:20,60,admin_store_settings_write']]);

        $routes->get('staff', [AdminStaffController::class, 'index'], ['filter' => ['auth', 'role:owner']]);
        $routes->post('staff', [AdminStaffController::class, 'create'], ['filter' => ['auth', 'role:owner', 'ratelimit:20,60,admin_staff_create']]);
        $routes->put('staff/(:num)', [AdminStaffController::class, 'update/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,admin_staff_update']]);
        $routes->patch('staff/(:num)/status', [AdminStaffController::class, 'updateStatus/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,admin_staff_update']]);
    });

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
