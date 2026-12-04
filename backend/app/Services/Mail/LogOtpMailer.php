<?php

declare(strict_types=1);

namespace App\Services\Mail;

use RuntimeException;

final class LogOtpMailer implements OtpMailerInterface
{
    public function __construct(
        private readonly string $environment = ENVIRONMENT,
    ) {
    }

    public function sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void
    {
        if ($this->environment === 'production') {
            throw new RuntimeException(
                'MAIL_DRIVER=log dilarang keras pada environment production (fail-closed).'
            );
        }

        log_message('info', '[DEV/TEST OTP] Email={email} Name={name} OTP={otp} TTL={ttl}m', [
            'email' => $recipientEmail,
            'name'  => $recipientName,
            'otp'   => $otp,
            'ttl'   => $ttlMinutes,
        ]);
    }
}
