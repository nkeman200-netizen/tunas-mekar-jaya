<?php

declare(strict_types=1);

namespace Config;

use App\Services\AddressService;
use App\Services\AuthContext;
use App\Services\AuthService;
use App\Services\JwtService;
use App\Services\Mail\LogOtpMailer;
use App\Services\Mail\OtpMailerInterface;
use App\Services\Mail\SmtpOtpMailer;
use App\Services\PasswordResetService;
use App\Services\ProfileService;
use App\Services\Region\RajaOngkirRegionGateway;
use App\Services\Region\RegionGatewayInterface;
use App\Services\Region\RegionService;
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
}
