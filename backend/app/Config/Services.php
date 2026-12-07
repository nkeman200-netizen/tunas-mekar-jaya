<?php

declare(strict_types=1);

namespace Config;

use App\Services\AddressService;
use App\Services\AdminDashboardService;
use App\Services\AdminOrderService;
use App\Services\AdminStaffService;
use App\Services\AdminStoreSettingsService;
use App\Services\AuthContext;
use App\Services\AuthService;
use App\Services\Catalog\AdminCategoryService;
use App\Services\Catalog\AdminProductImageService;
use App\Services\Catalog\AdminProductService;
use App\Services\Catalog\LocalProductImageStorage;
use App\Services\Catalog\ProductImageStorageInterface;
use App\Services\CartService;
use App\Services\CheckoutService;
use App\Services\JwtService;
use App\Services\Mail\LogOtpMailer;
use App\Services\Mail\OtpMailerInterface;
use App\Services\Mail\SmtpOtpMailer;
use App\Services\Notification\FcmGatewayInterface;
use App\Services\Notification\FirebaseFcmHttpV1Gateway;
use App\Services\Notification\NotificationService;
use App\Services\Notification\NullFcmGateway;
use App\Services\OrderAutoCancelService;
use App\Services\OrderCancellationService;
use App\Services\OrderPaymentService;
use App\Services\OrderTrackingService;
use App\Services\PasswordResetService;
use App\Services\Payment\MidtransGatewayInterface;
use App\Services\Payment\MidtransHttpGateway;
use App\Services\Payment\MidtransWebhookService;
use App\Services\ProfileService;
use App\Services\Region\RajaOngkirRegionGateway;
use App\Services\Region\RegionGatewayInterface;
use App\Services\Region\RegionService;
use App\Services\Report\OwnerSalesReportService;
use App\Services\Review\ReviewService;
use App\Services\Shipping\RajaOngkirShippingRateGateway;
use App\Services\Shipping\ShippingRateGatewayInterface;
use App\Services\Shipping\ShippingRateService;
use App\Services\Storefront\CustomerFavoriteService;
use App\Services\Voucher\VoucherService;
use App\Services\Storefront\StorefrontCatalogService;
use App\Services\StoreHelpService;
use CodeIgniter\Config\BaseService;
use RuntimeException;

/**
 * Services Configuration file.
 */
class Services extends BaseService
{
    public static function authContext(bool $getShared = true): AuthContext
    {
        if ($getShared) {
            return static::getSharedInstance('authContext');
        }

        return new AuthContext();
    }

    public static function jwtService(bool $getShared = true): JwtService
    {
        if ($getShared) {
            return static::getSharedInstance('jwtService');
        }

        return new JwtService();
    }

    public static function otpMailer(bool $getShared = true): OtpMailerInterface
    {
        if ($getShared) {
            return static::getSharedInstance('otpMailer');
        }

        $driver = strtolower(trim((string) env('MAIL_DRIVER', 'smtp')));

        if ($driver === 'log') {
            if (ENVIRONMENT === 'production') {
                throw new RuntimeException(
                    'MAIL_DRIVER=log tidak diizinkan pada environment production (fail-closed).'
                );
            }

            return new LogOtpMailer(ENVIRONMENT);
        }

        if ($driver !== 'smtp') {
            throw new RuntimeException(
                "MAIL_DRIVER '{$driver}' tidak didukung. Gunakan 'smtp' atau 'log' (khusus non-production)."
            );
        }

        return new SmtpOtpMailer();
    }

    public static function authService(bool $getShared = true): AuthService
    {
        if ($getShared) {
            return static::getSharedInstance('authService');
        }

        return new AuthService(static::jwtService());
    }

    public static function passwordResetService(bool $getShared = true): PasswordResetService
    {
        if ($getShared) {
            return static::getSharedInstance('passwordResetService');
        }

        return new PasswordResetService(
            null,
            static::authService(),
        );
    }

    public static function regionGateway(bool $getShared = true): RegionGatewayInterface
    {
        if ($getShared) {
            return static::getSharedInstance('regionGateway');
        }

        return new RajaOngkirRegionGateway();
    }

    public static function regionService(bool $getShared = true): RegionService
    {
        if ($getShared) {
            return static::getSharedInstance('regionService');
        }

        return new RegionService(static::regionGateway());
    }

    public static function profileService(bool $getShared = true): ProfileService
    {
        if ($getShared) {
            return static::getSharedInstance('profileService');
        }

        return new ProfileService();
    }

    public static function addressService(bool $getShared = true): AddressService
    {
        if ($getShared) {
            return static::getSharedInstance('addressService');
        }

        return new AddressService(static::regionService());
    }

    public static function storeHelpService(bool $getShared = true): StoreHelpService
    {
        if ($getShared) {
            return static::getSharedInstance('storeHelpService');
        }

        return new StoreHelpService();
    }

    public static function adminDashboardService(bool $getShared = true): AdminDashboardService
    {
        if ($getShared) {
            return static::getSharedInstance('adminDashboardService');
        }

        return new AdminDashboardService();
    }

    public static function adminStoreSettingsService(bool $getShared = true): AdminStoreSettingsService
    {
        if ($getShared) {
            return static::getSharedInstance('adminStoreSettingsService');
        }

        return new AdminStoreSettingsService();
    }

    public static function adminStaffService(bool $getShared = true): AdminStaffService
    {
        if ($getShared) {
            return static::getSharedInstance('adminStaffService');
        }

        return new AdminStaffService();
    }

    public static function productImageStorage(bool $getShared = true): ProductImageStorageInterface
    {
        if ($getShared) {
            return static::getSharedInstance('productImageStorage');
        }

        return new LocalProductImageStorage();
    }

    public static function adminCategoryService(bool $getShared = true): AdminCategoryService
    {
        if ($getShared) {
            return static::getSharedInstance('adminCategoryService');
        }

        return new AdminCategoryService();
    }

    public static function adminProductService(bool $getShared = true): AdminProductService
    {
        if ($getShared) {
            return static::getSharedInstance('adminProductService');
        }

        return new AdminProductService();
    }

    public static function adminProductImageService(bool $getShared = true): AdminProductImageService
    {
        if ($getShared) {
            return static::getSharedInstance('adminProductImageService');
        }

        return new AdminProductImageService(static::productImageStorage());
    }

    public static function storefrontCatalogService(bool $getShared = true): StorefrontCatalogService
    {
        if ($getShared) {
            return static::getSharedInstance('storefrontCatalogService');
        }

        return new StorefrontCatalogService();
    }

    public static function customerFavoriteService(bool $getShared = true): CustomerFavoriteService
    {
        if ($getShared) {
            return static::getSharedInstance('customerFavoriteService');
        }

        return new CustomerFavoriteService(null, static::storefrontCatalogService());
    }

    public static function shippingRateGateway(bool $getShared = true): ShippingRateGatewayInterface
    {
        if ($getShared) {
            return static::getSharedInstance('shippingRateGateway');
        }

        return new RajaOngkirShippingRateGateway();
    }

    public static function cartService(bool $getShared = true): CartService
    {
        if ($getShared) {
            return static::getSharedInstance('cartService');
        }

        return new CartService();
    }

    public static function shippingRateService(bool $getShared = true): ShippingRateService
    {
        if ($getShared) {
            return static::getSharedInstance('shippingRateService');
        }

        return new ShippingRateService(static::shippingRateGateway());
    }

    public static function voucherService(bool $getShared = true): VoucherService
    {
        if ($getShared) {
            return static::getSharedInstance('voucherService');
        }

        return new VoucherService();
    }

    public static function checkoutService(bool $getShared = true): CheckoutService
    {
        if ($getShared) {
            return static::getSharedInstance('checkoutService');
        }

        return new CheckoutService(static::shippingRateGateway(), null, static::voucherService());
    }

    public static function midtransGateway(bool $getShared = true): MidtransGatewayInterface
    {
        if ($getShared) {
            return static::getSharedInstance('midtransGateway');
        }

        return new MidtransHttpGateway();
    }

    public static function orderPaymentService(bool $getShared = true): OrderPaymentService
    {
        if ($getShared) {
            return static::getSharedInstance('orderPaymentService');
        }

        return new OrderPaymentService(static::midtransGateway(), null, static::notificationService());
    }

    public static function midtransWebhookService(bool $getShared = true): MidtransWebhookService
    {
        if ($getShared) {
            return static::getSharedInstance('midtransWebhookService');
        }

        return new MidtransWebhookService(null, static::orderPaymentService());
    }

    public static function orderAutoCancelService(bool $getShared = true): OrderAutoCancelService
    {
        if ($getShared) {
            return static::getSharedInstance('orderAutoCancelService');
        }

        return new OrderAutoCancelService(static::orderPaymentService());
    }

    public static function orderTrackingService(bool $getShared = true): OrderTrackingService
    {
        if ($getShared) {
            return static::getSharedInstance('orderTrackingService');
        }

        return new OrderTrackingService(
            static::orderPaymentService(),
            static::cartService(),
            null,
            static::notificationService(),
        );
    }

    public static function adminOrderService(bool $getShared = true): AdminOrderService
    {
        if ($getShared) {
            return static::getSharedInstance('adminOrderService');
        }

        return new AdminOrderService(
            static::orderPaymentService(),
            static::orderAutoCancelService(),
            null,
            static::notificationService(),
        );
    }

    public static function orderCancellationService(bool $getShared = true): OrderCancellationService
    {
        if ($getShared) {
            return static::getSharedInstance('orderCancellationService');
        }

        return new OrderCancellationService(
            static::orderPaymentService(),
            null,
            static::notificationService(),
        );
    }

    public static function fcmGateway(bool $getShared = true): FcmGatewayInterface
    {
        if ($getShared) {
            return static::getSharedInstance('fcmGateway');
        }

        $defaultDriver = ENVIRONMENT === 'testing' ? 'null' : 'firebase';
        $rawDriver     = trim((string) env('FCM_DRIVER', ''));
        $driver        = strtolower($rawDriver !== '' ? $rawDriver : $defaultDriver);

        if ($driver === 'null') {
            if (ENVIRONMENT === 'production') {
                throw new RuntimeException(
                    'FCM_DRIVER=null tidak diizinkan pada environment production (fail-closed).'
                );
            }

            return new NullFcmGateway(ENVIRONMENT);
        }

        if ($driver !== 'firebase') {
            throw new RuntimeException(
                "FCM_DRIVER '{$driver}' tidak didukung. Gunakan 'firebase' atau 'null' (khusus non-production)."
            );
        }

        return new FirebaseFcmHttpV1Gateway();
    }

    public static function notificationService(bool $getShared = true): NotificationService
    {
        if ($getShared) {
            return static::getSharedInstance('notificationService');
        }

        return new NotificationService(static::fcmGateway());
    }

    public static function reviewImageStorage(bool $getShared = true): ProductImageStorageInterface
    {
        if ($getShared) {
            return static::getSharedInstance('reviewImageStorage');
        }

        return new LocalProductImageStorage(
            FCPATH . 'uploads' . DIRECTORY_SEPARATOR . 'reviews',
            '/uploads/reviews',
        );
    }

    public static function reviewService(bool $getShared = true): ReviewService
    {
        if ($getShared) {
            return static::getSharedInstance('reviewService');
        }

        return new ReviewService(static::reviewImageStorage());
    }

    public static function ownerSalesReportService(bool $getShared = true): OwnerSalesReportService
    {
        if ($getShared) {
            return static::getSharedInstance('ownerSalesReportService');
        }

        return new OwnerSalesReportService();
    }
}
