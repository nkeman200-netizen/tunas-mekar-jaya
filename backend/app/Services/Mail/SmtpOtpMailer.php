<?php

declare(strict_types=1);

namespace App\Services\Mail;

use Config\Email;
use Config\Services;
use RuntimeException;

final class SmtpOtpMailer implements OtpMailerInterface
{
    public function sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void
    {
        $emailConfig           = new Email();
        $emailConfig->protocol = 'smtp';
        $mailer                = Services::email($emailConfig, false);

        $fromEmail = $emailConfig->fromEmail !== '' ? $emailConfig->fromEmail : 'no-reply@tunasmekarjaya.local';
        $fromName  = $emailConfig->fromName !== '' ? $emailConfig->fromName : 'Tunas Mekar Jaya';

        $mailer->setFrom($fromEmail, $fromName);
        $mailer->setTo($recipientEmail);
        $mailer->setSubject('Kode OTP Reset Kata Sandi — Tunas Mekar Jaya');
        $mailer->setMessage(
            "Halo {$recipientName},\n\n"
            . "Kode OTP reset kata sandi akun Tunas Mekar Jaya Anda adalah: {$otp}\n"
            . "Kode ini berlaku selama {$ttlMinutes} menit dan tidak boleh dibagikan kepada siapa pun.\n\n"
            . "Jika Anda tidak merasa meminta reset kata sandi, abaikan email ini."
        );

        if (! $mailer->send(false)) {
            throw new RuntimeException('Gagal mengirim email OTP melalui SMTP.');
        }
    }
}
