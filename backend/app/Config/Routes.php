<?php

declare(strict_types=1);

use App\Controllers\Api\V1\AddressController;
use App\Controllers\Api\V1\AdminCategoryController;
use App\Controllers\Api\V1\AdminDashboardController;
use App\Controllers\Api\V1\AdminOrderController;
use App\Controllers\Api\V1\AdminOwnerCancellationController;
use App\Controllers\Api\V1\AdminOwnerReportController;
use App\Controllers\Api\V1\AdminOwnerVoucherController;
use App\Controllers\Api\V1\AdminProductController;
use App\Controllers\Api\V1\AdminProductImageController;
use App\Controllers\Api\V1\AdminReviewController;
use App\Controllers\Api\V1\AdminStaffController;
use App\Controllers\Api\V1\AdminStoreSettingsController;
use App\Controllers\Api\V1\AuthController;
use App\Controllers\Api\V1\CartController;
use App\Controllers\Api\V1\CheckoutController;
use App\Controllers\Api\V1\CheckoutVoucherController;
use App\Controllers\Api\V1\CustomerFavoriteController;
use App\Controllers\Api\V1\DeviceTokenController;
use App\Controllers\Api\V1\HealthController;
use App\Controllers\Api\V1\MidtransWebhookController;
use App\Controllers\Api\V1\NotificationController;
use App\Controllers\Api\V1\OrderPaymentController;
use App\Controllers\Api\V1\OrderReviewController;
use App\Controllers\Api\V1\OrderTrackingController;
use App\Controllers\Api\V1\ProductReviewController;
use App\Controllers\Api\V1\ProfileController;
use App\Controllers\Api\V1\RegionController;
use App\Controllers\Api\V1\ShippingController;
use App\Controllers\Api\V1\StorefrontCatalogController;
use App\Controllers\Api\V1\StoreHelpController;
use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */
$routes->get('/', 'Home::index');

$routes->group('api/v1', static function (RouteCollection $routes): void {
    $routes->get('health', [HealthController::class, 'index']);

    // Etalase Publik (Guest & Customer)
    $routes->get('categories', [StorefrontCatalogController::class, 'categories']);
    $routes->get('products/highlights', [StorefrontCatalogController::class, 'highlights']);
    $routes->get('products', [StorefrontCatalogController::class, 'products']);
    $routes->get('products/(:segment)/reviews', [ProductReviewController::class, 'index/$1']);
    $routes->get('products/(:segment)', [StorefrontCatalogController::class, 'show/$1']);

    // Favorit / Wishlist (Eksklusif Customer)
    $routes->get('favorites', [CustomerFavoriteController::class, 'index'], ['filter' => ['auth', 'role:customer']]);
    $routes->post('favorites/(:num)', [CustomerFavoriteController::class, 'add/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:60,60,favorites_write']]);
    $routes->delete('favorites/(:num)', [CustomerFavoriteController::class, 'remove/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:60,60,favorites_write']]);

    // Keranjang Parsial, Cek Ongkir, & Checkout 1 Layar (Eksklusif Customer — E2-S4a)
    $cartReadFilter  = ['filter' => ['auth', 'role:customer']];
    $cartWriteFilter = ['filter' => ['auth', 'role:customer', 'ratelimit:60,60,cart_write']];
    $routes->get('cart', [CartController::class, 'index'], $cartReadFilter);
    $routes->post('cart/items', [CartController::class, 'addItem'], $cartWriteFilter);
    $routes->put('cart/items/(:num)', [CartController::class, 'updateItem/$1'], $cartWriteFilter);
    $routes->delete('cart/items/(:num)', [CartController::class, 'removeItem/$1'], $cartWriteFilter);

    $routes->post('shipping/rates', [ShippingController::class, 'rates'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,shipping_rates']]);
    $routes->post('checkout/validate-voucher', [CheckoutVoucherController::class, 'validateCode'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,checkout_voucher_validate']]);
    $routes->post('checkout', [CheckoutController::class, 'create'], ['filter' => ['auth', 'role:customer', 'ratelimit:20,60,checkout_create']]);

    // Pelacakan Pesanan Customer & Pembayaran Midtrans Snap Sandbox (Eksklusif Customer — E2-S5a & E2-S7a)
    $routes->get('orders', [OrderTrackingController::class, 'index'], ['filter' => ['auth', 'role:customer', 'ratelimit:60,60,customer_orders_list']]);
    $routes->get('orders/(:num)', [OrderPaymentController::class, 'show/$1'], ['filter' => ['auth', 'role:customer']]);
    $routes->post('orders/(:num)/payment-token', [OrderPaymentController::class, 'paymentToken/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,order_payment_token']]);
    $routes->post('orders/(:num)/payment-status/sync', [OrderPaymentController::class, 'syncPaymentStatus/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,order_payment_sync']]);
    $routes->post('orders/(:num)/confirm-received', [OrderTrackingController::class, 'confirmReceived/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,order_confirm']]);
    $routes->post('orders/(:num)/buy-again', [OrderTrackingController::class, 'buyAgain/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,order_buy_again']]);
    $routes->post('orders/(:num)/cancel', [OrderTrackingController::class, 'cancel/$1'], ['filter' => ['auth', 'role:customer', 'ratelimit:20,60,order_cancel']]);
    $routes->post('orders/(:num)/items/(:num)/review', [OrderReviewController::class, 'create/$1/$2'], ['filter' => ['auth', 'role:customer', 'ratelimit:30,60,review_write']]);

    // Device Tokens FCM & Kotak Masuk Notifikasi (Seluruh User Terautentikasi — E3-S1a / FR-26)
    $routes->post('device-tokens', [DeviceTokenController::class, 'store'], ['filter' => ['auth', 'ratelimit:30,60,device_token_write']]);
    $routes->delete('device-tokens', [DeviceTokenController::class, 'destroy'], ['filter' => ['auth', 'ratelimit:30,60,device_token_write']]);
    $routes->get('notifications', [NotificationController::class, 'index'], ['filter' => ['auth', 'ratelimit:60,60,notifications_list']]);
    $routes->get('notifications/unread-count', [NotificationController::class, 'unreadCount'], ['filter' => ['auth', 'ratelimit:60,60,notifications_list']]);
    $routes->patch('notifications/read-all', [NotificationController::class, 'markAllRead'], ['filter' => ['auth', 'ratelimit:30,60,notifications_write']]);
    $routes->patch('notifications/(:num)/read', [NotificationController::class, 'markRead/$1'], ['filter' => ['auth', 'ratelimit:60,60,notifications_write']]);

    // Webhook Midtrans Server-to-Server (Publik non-JWT + SHA-512 Signature + Bucket Terisolasi — E2-S6)
    $routes->post('webhooks/midtrans', [MidtransWebhookController::class, 'handle'], ['filter' => 'ratelimit:120,60,midtrans_webhook']);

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

    $routes->group('admin', static function (RouteCollection $routes): void {
        $staffOrOwner = ['auth', 'role:staff,owner'];
        $adminWrite   = ['auth', 'role:staff,owner', 'ratelimit:30,60,admin_catalog_write'];
        $adminUpload  = ['auth', 'role:staff,owner', 'ratelimit:20,60,admin_catalog_upload'];

        // Dashboard Operasional, Pengaturan Toko & Akun Staff (E2-S2a)
        $routes->get('dashboard', [AdminDashboardController::class, 'index'], ['filter' => $staffOrOwner]);

        $routes->get('store-settings', [AdminStoreSettingsController::class, 'show'], ['filter' => ['auth', 'role:owner']]);
        $routes->put('store-settings', [AdminStoreSettingsController::class, 'update'], ['filter' => ['auth', 'role:owner', 'ratelimit:20,60,admin_store_settings_write']]);

        $routes->get('staff', [AdminStaffController::class, 'index'], ['filter' => ['auth', 'role:owner']]);
        $routes->post('staff', [AdminStaffController::class, 'create'], ['filter' => ['auth', 'role:owner', 'ratelimit:20,60,admin_staff_create']]);
        $routes->put('staff/(:num)', [AdminStaffController::class, 'update/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,admin_staff_update']]);
        $routes->patch('staff/(:num)/status', [AdminStaffController::class, 'updateStatus/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,admin_staff_update']]);

        // Kategori Katalog Admin
        $routes->get('categories', [AdminCategoryController::class, 'index'], ['filter' => $staffOrOwner]);
        $routes->post('categories', [AdminCategoryController::class, 'create'], ['filter' => $adminWrite]);
        $routes->put('categories/(:segment)', [AdminCategoryController::class, 'update/$1'], ['filter' => $adminWrite]);
        $routes->delete('categories/(:segment)', [AdminCategoryController::class, 'delete/$1'], ['filter' => $adminWrite]);

        // Produk & Stok Katalog Admin (Soft Delete + Restore)
        $routes->get('products', [AdminProductController::class, 'index'], ['filter' => $staffOrOwner]);
        $routes->get('products/(:segment)', [AdminProductController::class, 'show/$1'], ['filter' => $staffOrOwner]);
        $routes->post('products', [AdminProductController::class, 'create'], ['filter' => $adminWrite]);
        $routes->put('products/(:segment)', [AdminProductController::class, 'update/$1'], ['filter' => $adminWrite]);
        $routes->patch('products/(:segment)/stock', [AdminProductController::class, 'updateStock/$1'], ['filter' => $adminWrite]);
        $routes->delete('products/(:segment)', [AdminProductController::class, 'delete/$1'], ['filter' => $adminWrite]);
        $routes->post('products/(:segment)/restore', [AdminProductController::class, 'restore/$1'], ['filter' => $adminWrite]);

        // Galeri Foto Produk Admin
        $routes->post('products/(:segment)/images', [AdminProductImageController::class, 'upload/$1'], ['filter' => $adminUpload]);
        $routes->patch('products/(:segment)/images/(:segment)/primary', [AdminProductImageController::class, 'setPrimary/$1/$2'], ['filter' => $adminWrite]);
        $routes->delete('products/(:segment)/images/(:segment)', [AdminProductImageController::class, 'delete/$1/$2'], ['filter' => $adminWrite]);

        // Kelola Pesanan Masuk Admin (Staff & Owner — E2-S7a)
        $routes->get('orders', [AdminOrderController::class, 'index'], ['filter' => ['auth', 'role:staff,owner', 'ratelimit:120,60,admin_orders_list']]);
        $routes->get('orders/(:num)', [AdminOrderController::class, 'show/$1'], ['filter' => $staffOrOwner]);
        $routes->patch('orders/(:num)/status', [AdminOrderController::class, 'updateStatus/$1'], ['filter' => ['auth', 'role:staff,owner', 'ratelimit:60,60,admin_order_status']]);

        // Pusat Persetujuan Pembatalan & Refund (Eksklusif Owner — E2-S8a / RULE-11)
        $ownerOnlyList   = ['auth', 'role:owner', 'ratelimit:60,60,owner_cancellations_list'];
        $ownerOnlyAction = ['auth', 'role:owner', 'ratelimit:30,60,owner_cancellation_action'];
        $routes->get('owner/cancellations', [AdminOwnerCancellationController::class, 'index'], ['filter' => $ownerOnlyList]);
        $routes->post('owner/cancellations/(:num)/approve', [AdminOwnerCancellationController::class, 'approve/$1'], ['filter' => $ownerOnlyAction]);
        $routes->post('owner/cancellations/(:num)/reject', [AdminOwnerCancellationController::class, 'reject/$1'], ['filter' => $ownerOnlyAction]);
        $routes->patch('owner/cancellations/(:num)/refund', [AdminOwnerCancellationController::class, 'updateRefund/$1'], ['filter' => $ownerOnlyAction]);

        // Voucher Diskon Non-Stackable (Eksklusif Owner — E3-S3a / FR-28 / RULE-11)
        $routes->get('owner/vouchers', [AdminOwnerVoucherController::class, 'index'], ['filter' => ['auth', 'role:owner', 'ratelimit:60,60,owner_vouchers_list']]);
        $routes->post('owner/vouchers', [AdminOwnerVoucherController::class, 'create'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,owner_vouchers_write']]);
        $routes->put('owner/vouchers/(:num)', [AdminOwnerVoucherController::class, 'update/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,owner_vouchers_write']]);
        $routes->patch('owner/vouchers/(:num)/toggle', [AdminOwnerVoucherController::class, 'toggle/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,owner_vouchers_write']]);

        // Pantau Ulasan (Staff & Owner) & Moderasi Sembunyikan (Eksklusif Owner — E3-S2a / RULE-11)
        $routes->get('reviews', [AdminReviewController::class, 'index'], ['filter' => ['auth', 'role:staff,owner', 'ratelimit:60,60,admin_reviews_list']]);
        $routes->patch('owner/reviews/(:num)/visibility', [AdminReviewController::class, 'updateVisibility/$1'], ['filter' => ['auth', 'role:owner', 'ratelimit:30,60,owner_review_moderation']]);

        // Laporan Ringkas Penjualan (Eksklusif Owner — E3-S4a / FR-25 / RULE-11)
        $routes->get('owner/reports/sales', [AdminOwnerReportController::class, 'sales'], ['filter' => ['auth', 'role:owner', 'ratelimit:60,60,owner_reports_read']]);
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
