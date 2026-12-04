<?php

declare(strict_types=1);

namespace App\Services\Mail;

interface OtpMailerInterface
{
    public function sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void;
}
