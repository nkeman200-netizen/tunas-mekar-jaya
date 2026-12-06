<?php

declare(strict_types=1);

namespace Config;

use App\Services\AdminDashboardService;
use App\Services\AdminStaffService;
use App\Services\AdminStoreSettingsService;
use App\Services\AuthContext;
use App\Services\AuthService;
use App\Services\JwtService;
use App\Services\Mail\LogOtpMailer;
use App\Services\Mail\OtpMailerInterface;
use App\Services\Mail\SmtpOtpMailer;
use App\Services\PasswordResetService;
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
}
