<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\ApiDomainException;
use App\Services\Mail\OtpMailerInterface;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use RuntimeException;
use Throwable;

final class PasswordResetService
{
    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private ?OtpMailerInterface $otpMailer;
    private AuthService $authService;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?OtpMailerInterface $otpMailer = null,
        ?AuthService $authService = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn              = $db ?? db_connect();
        $this->db          = $conn;
        $this->otpMailer   = $otpMailer;
        $this->authService = $authService ?? Services::authService();
    }

    public function forgotPassword(string $email): void
    {
        $normalizedEmail = strtolower(trim($email));
        $ttlMinutes      = max(1, (int) env('OTP_TTL_MINUTES', 10));
        $cooldownSeconds = max(1, (int) env('OTP_COOLDOWN_SECONDS', 60));

        $nowTs      = time();
        $nowSql     = date('Y-m-d H:i:s', $nowTs);
        $expiresSql = date('Y-m-d H:i:s', $nowTs + ($ttlMinutes * 60));

        $userRow = $this->db->query(
            'SELECT id, name, email, is_active FROM users WHERE email = ? AND is_active = 1',
            [$normalizedEmail],
        )->getRowArray();

        // Anti-enumerasi: jika akun tidak ada atau nonaktif, kembalikan diam-diam (Controller balas 200 generik)
        if (! is_array($userRow)) {
            return;
        }

        $userId        = (int) $userRow['id'];
        $recipientName = (string) $userRow['name'];
        $otp           = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        $otpHash       = hash('sha256', $otp);
        $insertedOtpId = null;

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            // Kunci baris user untuk mencegah race condition double-submit cooldown (Keputusan 5A)
            $lockedUser = $this->db->query(
                'SELECT id FROM users WHERE id = ? FOR UPDATE',
                [$userId],
            )->getRowArray();

            if (! is_array($lockedUser)) {
                $this->rollbackIfActive();

                return;
            }

            $latestOtp = $this->db->query(
                'SELECT id, created_at FROM password_reset_tokens WHERE user_id = ? ORDER BY id DESC LIMIT 1',
                [$userId],
            )->getRowArray();

            if (is_array($latestOtp) && ($nowTs - strtotime((string) $latestOtp['created_at'])) < $cooldownSeconds) {
                $this->rollbackIfActive();

                return;
            }

            // Invalidasi OTP aktif sebelumnya milik user
            $invalidated = $this->db->query(
                'UPDATE password_reset_tokens SET used_at = ? WHERE user_id = ? AND used_at IS NULL',
                [$nowSql, $userId],
            );

            $inserted = $this->db->table('password_reset_tokens')->insert([
                'user_id'    => $userId,
                'otp_hash'   => $otpHash,
                'attempts'   => 0,
                'expires_at' => $expiresSql,
                'used_at'    => null,
                'created_at' => $nowSql,
            ]);

            if ($invalidated === false || $inserted === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal membuat token OTP reset kata sandi.');
            }

            $insertedOtpId = (int) $this->db->insertID();
            $this->db->transCommit();
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }

        // Keputusan A2: kirim email di luar DB lock; bila SMTP gagal -> log bebas OTP, hapus baris OTP, & lempar 503
        try {
            $mailer = $this->otpMailer ?? Services::otpMailer();
            $mailer->sendOtp($normalizedEmail, $recipientName, $otp, $ttlMinutes);
        } catch (Throwable $e) {
            log_message('error', 'Gagal mengirim email OTP untuk user #{userId}: {message}', [
                'userId'  => $userId,
                'message' => $e->getMessage(),
            ]);

            if ($insertedOtpId !== null && $insertedOtpId > 0) {
                try {
                    $this->db->query('DELETE FROM password_reset_tokens WHERE id = ?', [$insertedOtpId]);
                } catch (Throwable $cleanupError) {
                    log_message('error', 'Gagal membersihkan baris OTP #{otpId} pasca-kegagalan SMTP: {message}', [
                        'otpId'   => $insertedOtpId,
                        'message' => $cleanupError->getMessage(),
                    ]);
                }
            }

            throw new ApiDomainException(
                'SERVICE_UNAVAILABLE',
                'Layanan pengiriman email OTP sedang tidak tersedia. Silakan coba lagi beberapa saat.',
                503,
            );
        }
    }

    public function resetPassword(string $email, string $otp, string $newPassword): void
    {
        $normalizedEmail = strtolower(trim($email));
        $maxAttempts     = max(1, (int) env('OTP_MAX_ATTEMPTS', 5));
        $nowTs           = time();
        $nowSql          = date('Y-m-d H:i:s', $nowTs);

        $userRow = $this->db->query(
            'SELECT id FROM users WHERE email = ? AND is_active = 1',
            [$normalizedEmail],
        )->getRowArray();

        if (! is_array($userRow)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Kode OTP tidak valid atau sudah kedaluwarsa.',
                422,
                ['otp' => 'Kode OTP tidak valid atau sudah kedaluwarsa.'],
            );
        }

        $userId       = (int) $userRow['id'];
        $submittedSha = hash('sha256', $otp);

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            // Urutan lock kanonik (users -> password_reset_tokens -> refresh_tokens) mencegah AB-BA deadlock dengan forgotPassword()
            $lockedUser = $this->db->query(
                'SELECT id, is_active FROM users WHERE id = ? FOR UPDATE',
                [$userId],
            )->getRowArray();

            if (! is_array($lockedUser) || (int) ($lockedUser['is_active'] ?? 0) !== 1) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kode OTP tidak valid atau sudah kedaluwarsa.',
                    422,
                    ['otp' => 'Kode OTP tidak valid atau sudah kedaluwarsa.'],
                );
            }

            $tokenRow = $this->db->query(
                'SELECT id, otp_hash, attempts, expires_at, used_at FROM password_reset_tokens WHERE user_id = ? AND used_at IS NULL ORDER BY id DESC LIMIT 1 FOR UPDATE',
                [$userId],
            )->getRowArray();

            if (! is_array($tokenRow)) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kode OTP tidak valid atau sudah kedaluwarsa.',
                    422,
                    ['otp' => 'Kode OTP tidak valid atau sudah kedaluwarsa.'],
                );
            }

            $tokenId  = (int) $tokenRow['id'];
            $attempts = (int) $tokenRow['attempts'];

            if (strtotime((string) $tokenRow['expires_at']) <= $nowTs || $attempts >= $maxAttempts) {
                $marked = $this->db->query(
                    'UPDATE password_reset_tokens SET used_at = ? WHERE id = ?',
                    [$nowSql, $tokenId],
                );

                if ($marked === false || $this->db->transStatus() === false) {
                    $this->rollbackIfActive();

                    throw new RuntimeException('Gagal menandai OTP kedaluwarsa.');
                }

                $this->db->transCommit();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kode OTP tidak valid atau sudah kedaluwarsa.',
                    422,
                    ['otp' => 'Kode OTP tidak valid atau sudah kedaluwarsa.'],
                );
            }

            if (! hash_equals((string) $tokenRow['otp_hash'], $submittedSha)) {
                $nextAttempts = $attempts + 1;
                $usedAtValue  = $nextAttempts >= $maxAttempts ? $nowSql : null;

                $updated = $this->db->query(
                    'UPDATE password_reset_tokens SET attempts = ?, used_at = ? WHERE id = ?',
                    [$nextAttempts, $usedAtValue, $tokenId],
                );

                if ($updated === false || $this->db->transStatus() === false) {
                    $this->rollbackIfActive();

                    throw new RuntimeException('Gagal mencatat percobaan OTP gagal.');
                }

                // Wajib COMMIT dulu sebelum lempar 422 agar counter attempts tidak ikut ter-rollback!
                $this->db->transCommit();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kode OTP tidak valid atau sudah kedaluwarsa.',
                    422,
                    ['otp' => 'Kode OTP salah.'],
                );
            }

            // OTP valid: baru jalankan Argon2id hashing setelah hash_equals() lulus (anti timing oracle & DoS)
            $hashAlgo = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
            $newHash  = password_hash($newPassword, $hashAlgo);

            // Tandai terpakai, ubah sandi + naikkan token_version (B2), & cabut 100% refresh_tokens
            $usedOtp = $this->db->query(
                'UPDATE password_reset_tokens SET used_at = ? WHERE id = ?',
                [$nowSql, $tokenId],
            );
            $updatedUser = $this->db->query(
                'UPDATE users SET password_hash = ?, token_version = token_version + 1, updated_at = ? WHERE id = ?',
                [$newHash, $nowSql, $userId],
            );
            $revokedAll = $this->db->query(
                'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
                [$nowSql, $userId],
            );

            if ($usedOtp === false || $updatedUser === false || $revokedAll === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal memperbarui kata sandi melalui OTP.');
            }

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }

        // Hapus throttle login_fail_* agar user langsung dapat login dengan sandi baru
        $this->authService->clearLoginThrottle($normalizedEmail);
        Services::notificationService()->revokeAllUserTokens($userId);
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
