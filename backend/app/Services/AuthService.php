<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use App\Models\UserModel;
use CodeIgniter\Cache\CacheInterface;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use Config\Services;
use RuntimeException;
use Throwable;

final class AuthService
{
    private const DUMMY_BCRYPT_HASH   = '$2y$10$abcdefghijklmnopqrstuuABCDEFGHIJKLMNOPQRSTUVWXYZ01234';
    private const DUMMY_ARGON2ID_HASH = '$argon2id$v=19$m=65536,t=4,p=1$YWFhYWFhYWFhYWFhYWFhYQ$AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private JwtService $jwtService;
    private CacheInterface $cache;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?JwtService $jwtService = null,
        ?BaseConnection $db = null,
        ?CacheInterface $cache = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn             = $db ?? db_connect();
        $this->db         = $conn;
        $this->jwtService = $jwtService ?? Services::jwtService();
        $this->cache      = $cache ?? Services::cache();
    }

    public static function loginFailCacheKey(string $normalizedEmail): string
    {
        return 'login_fail_' . hash('sha256', $normalizedEmail);
    }

    public function clearLoginThrottle(string $email): void
    {
        $normalizedEmail = $this->normalizeEmail($email);

        try {
            $this->cache->delete(self::loginFailCacheKey($normalizedEmail));
        } catch (Throwable $e) {
            log_message('error', 'Gagal membersihkan cache throttle login: {message}', [
                'message' => $e->getMessage(),
            ]);
        }
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{
     *     user: array<string, mixed>,
     *     access_token: string,
     *     refresh_token: string,
     *     token_type: string,
     *     expires_in: int
     * }
     */
    public function register(array $payload): array
    {
        $name  = trim((string) ($payload['name'] ?? ''));
        $email = $this->normalizeEmail((string) ($payload['email'] ?? ''));
        $phone = (isset($payload['phone']) && is_string($payload['phone']) && trim($payload['phone']) !== '')
            ? trim($payload['phone'])
            : null;
        $password = (string) ($payload['password'] ?? '');

        $nowTs      = time();
        $nowSql     = date('Y-m-d H:i:s', $nowTs);
        $expiresSql = date('Y-m-d H:i:s', $nowTs + $this->jwtService->refreshTtl());

        $hashAlgo     = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
        $passwordHash = password_hash($password, $hashAlgo);

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            // Anti-Spoofing: role & is_active & token_version dipaksa keras di server
            $inserted = $this->db->table('users')->insert([
                'name'          => $name,
                'email'         => $email,
                'phone'         => $phone,
                'password_hash' => $passwordHash,
                'role'          => 'customer',
                'is_active'     => 1,
                'token_version' => 1,
                'created_at'    => $nowSql,
                'updated_at'    => $nowSql,
            ]);

            if ($inserted === false) {
                $dbErrorCode = (int) ($this->db->error()['code'] ?? 0);
                $this->rollbackIfActive();

                if ($dbErrorCode === 1062) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Permintaan tidak valid. Periksa kembali field input Anda.',
                        422,
                        ['email' => 'Email sudah terdaftar.'],
                    );
                }

                throw new RuntimeException('Gagal menyimpan akun pengguna baru.');
            }

            $userId = (int) $this->db->insertID();
            $row    = (new UserModel($this->db))->find($userId);
            if (! is_array($row)) {
                throw new RuntimeException('Pengguna yang baru dibuat tidak ditemukan.');
            }

            $authUser = AuthenticatedUser::fromRow($row);
            $access   = $this->jwtService->issueAccessToken($authUser);
            $refresh  = $this->jwtService->generateRefreshToken();

            $tokenSaved = $this->db->table('refresh_tokens')->insert([
                'user_id'    => $authUser->id,
                'token_hash' => $refresh['hash'],
                'expires_at' => $expiresSql,
                'revoked_at' => null,
                'created_at' => $nowSql,
            ]);

            if ($tokenSaved === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal menyimpan sesi registrasi.');
            }

            $this->db->transCommit();

            return [
                'user'          => $authUser->toPublicArray(),
                'access_token'  => $access['token'],
                'refresh_token' => $refresh['plain'],
                'token_type'    => 'Bearer',
                'expires_in'    => $access['expires_in'],
            ];
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (DatabaseException $e) {
            $this->rollbackIfActive();

            $dbErrorCode = (int) ($this->db->error()['code'] ?? 0);
            if ($dbErrorCode === 1062 || (int) $e->getCode() === 1062 || str_contains($e->getMessage(), 'Duplicate entry')) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Permintaan tidak valid. Periksa kembali field input Anda.',
                    422,
                    ['email' => 'Email sudah terdaftar.'],
                );
            }

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    /**
     * @return array{
     *     user: array<string, mixed>,
     *     access_token: string,
     *     refresh_token: string,
     *     token_type: string,
     *     expires_in: int
     * }
     */
    public function login(string $email, string $password): array
    {
        $normalizedEmail = $this->normalizeEmail($email);
        $this->assertNotLoginThrottled($normalizedEmail);

        $userRow = (new UserModel($this->db))->where('email', $normalizedEmail)->first();

        if (! is_array($userRow)) {
            $dummyHash = defined('PASSWORD_ARGON2ID') ? self::DUMMY_ARGON2ID_HASH : self::DUMMY_BCRYPT_HASH;
            password_verify($password, $dummyHash);
            $this->recordLoginFailure($normalizedEmail);

            throw new ApiDomainException(
                'INVALID_CREDENTIALS',
                'Email atau kata sandi salah.',
                401,
            );
        }

        if (! password_verify($password, (string) $userRow['password_hash'])) {
            $this->recordLoginFailure($normalizedEmail);

            throw new ApiDomainException(
                'INVALID_CREDENTIALS',
                'Email atau kata sandi salah.',
                401,
            );
        }

        if ((int) $userRow['is_active'] !== 1) {
            throw new ApiDomainException(
                'ACCOUNT_INACTIVE',
                'Akun Anda sedang dinonaktifkan. Hubungi pengelola toko.',
                401,
            );
        }

        $this->clearLoginThrottle($normalizedEmail);

        $authUser   = AuthenticatedUser::fromRow($userRow);
        $access     = $this->jwtService->issueAccessToken($authUser);
        $refresh    = $this->jwtService->generateRefreshToken();
        $nowTs      = time();
        $nowSql     = date('Y-m-d H:i:s', $nowTs);
        $expiresSql = date('Y-m-d H:i:s', $nowTs + $this->jwtService->refreshTtl());

        $inserted = $this->db->table('refresh_tokens')->insert([
            'user_id'    => $authUser->id,
            'token_hash' => $refresh['hash'],
            'expires_at' => $expiresSql,
            'revoked_at' => null,
            'created_at' => $nowSql,
        ]);

        if ($inserted === false) {
            throw new RuntimeException('Gagal menyimpan refresh token sesi login.');
        }

        return [
            'user'          => $authUser->toPublicArray(),
            'access_token'  => $access['token'],
            'refresh_token' => $refresh['plain'],
            'token_type'    => 'Bearer',
            'expires_in'    => $access['expires_in'],
        ];
    }

    /**
     * @return array{
     *     user: array<string, mixed>,
     *     access_token: string,
     *     refresh_token: string,
     *     token_type: string,
     *     expires_in: int
     * }
     */
    public function refresh(string $plainRefreshToken): array
    {
        $tokenHash  = hash('sha256', $plainRefreshToken);
        $nowTs      = time();
        $nowSql     = date('Y-m-d H:i:s', $nowTs);
        $expiresSql = date('Y-m-d H:i:s', $nowTs + $this->jwtService->refreshTtl());

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $tokenRow = $this->db->query(
                'SELECT id, user_id, expires_at, revoked_at FROM refresh_tokens WHERE token_hash = ? FOR UPDATE',
                [$tokenHash],
            )->getRowArray();

            if (! is_array($tokenRow)) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'REFRESH_TOKEN_INVALID',
                    'Refresh token tidak valid atau sudah kedaluwarsa.',
                    401,
                );
            }

            $userId = (int) $tokenRow['user_id'];

            // Strict Reuse Detection (RFC 9700): cek revoked_at LEBIH DULU sebelum expires_at
            if ($tokenRow['revoked_at'] !== null) {
                $revokedAll = $this->db->query(
                    'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
                    [$nowSql, $userId],
                );

                if ($revokedAll === false || $this->db->transStatus() === false) {
                    $this->rollbackIfActive();

                    throw new RuntimeException('Gagal mencabut seluruh sesi saat reuse detection.');
                }

                $this->db->transCommit();

                // Keputusan B2: naikkan token_version di luar lock refresh_tokens (0 risiko deadlock, matikan JWT penyerang dalam 0 detik)
                $this->db->query(
                    'UPDATE users SET token_version = token_version + 1, updated_at = ? WHERE id = ?',
                    [$nowSql, $userId],
                );
                Services::notificationService()->revokeAllUserTokens($userId);

                throw new ApiDomainException(
                    'REFRESH_TOKEN_REUSED',
                    'Refresh token terdeteksi dipakai ulang. Seluruh sesi aktif Anda telah dicabut demi keamanan.',
                    401,
                );
            }

            if (strtotime((string) $tokenRow['expires_at']) <= $nowTs) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'REFRESH_TOKEN_INVALID',
                    'Refresh token tidak valid atau sudah kedaluwarsa.',
                    401,
                );
            }

            // SELECT biasa tanpa FOR SHARE (mencegah siklus deadlock refresh_tokens -> users vs users -> refresh_tokens)
            $userRow = $this->db->query(
                'SELECT id, name, email, phone, role, is_active, token_version, created_at FROM users WHERE id = ?',
                [$userId],
            )->getRowArray();

            if (! is_array($userRow) || (int) $userRow['is_active'] !== 1) {
                $this->db->query(
                    'UPDATE refresh_tokens SET revoked_at = ? WHERE id = ?',
                    [$nowSql, (int) $tokenRow['id']],
                );

                if ($this->db->transStatus() === false) {
                    $this->rollbackIfActive();

                    throw new RuntimeException('Gagal mencabut refresh token akun nonaktif.');
                }

                $this->db->transCommit();

                throw new ApiDomainException(
                    'ACCOUNT_INACTIVE',
                    'Akun Anda sedang dinonaktifkan. Hubungi pengelola toko.',
                    401,
                );
            }

            $authUser   = AuthenticatedUser::fromRow($userRow);
            $access     = $this->jwtService->issueAccessToken($authUser);
            $newRefresh = $this->jwtService->generateRefreshToken();

            $revokedOld = $this->db->query(
                'UPDATE refresh_tokens SET revoked_at = ? WHERE id = ?',
                [$nowSql, (int) $tokenRow['id']],
            );
            $insertedNew = $this->db->table('refresh_tokens')->insert([
                'user_id'    => $authUser->id,
                'token_hash' => $newRefresh['hash'],
                'expires_at' => $expiresSql,
                'revoked_at' => null,
                'created_at' => $nowSql,
            ]);

            if ($revokedOld === false || $insertedNew === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal merotasi refresh token.');
            }

            $this->db->transCommit();

            return [
                'user'          => $authUser->toPublicArray(),
                'access_token'  => $access['token'],
                'refresh_token' => $newRefresh['plain'],
                'token_type'    => 'Bearer',
                'expires_in'    => $access['expires_in'],
            ];
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    public function logout(AuthenticatedUser $user, string $plainRefreshToken): void
    {
        $tokenHash = hash('sha256', $plainRefreshToken);
        $nowSql    = date('Y-m-d H:i:s', time());

        // Anti-IDOR: hanya mencabut refresh_token milik user terautentikasi (idempoten 200)
        $revoked = $this->db->query(
            'UPDATE refresh_tokens SET revoked_at = ? WHERE token_hash = ? AND user_id = ? AND revoked_at IS NULL',
            [$nowSql, $tokenHash, $user->id],
        );

        if ($revoked === false) {
            throw new RuntimeException('Gagal mencabut refresh token saat logout.');
        }
    }

    /**
     * Keputusan 4A & B2: ubah sandi, naikkan token_version (matikan JWT lama), cabut 100% refresh token lama,
     * dan terbitkan pasangan token baru untuk perangkat aktif.
     *
     * @return array{
     *     access_token: string,
     *     refresh_token: string,
     *     token_type: string,
     *     expires_in: int
     * }
     */
    public function changePassword(AuthenticatedUser $user, string $currentPassword, string $newPassword): array
    {
        $userModel = new UserModel($this->db);
        $userRow   = $userModel->find($user->id);

        if (! is_array($userRow) || ! password_verify($currentPassword, (string) $userRow['password_hash'])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Kata sandi saat ini tidak sesuai.',
                422,
                ['current_password' => 'Kata sandi saat ini salah.'],
            );
        }

        $hashAlgo   = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
        $newHash    = password_hash($newPassword, $hashAlgo);
        $nowTs      = time();
        $nowSql     = date('Y-m-d H:i:s', $nowTs);
        $expiresSql = date('Y-m-d H:i:s', $nowTs + $this->jwtService->refreshTtl());

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $updatedUser = $this->db->query(
                'UPDATE users SET password_hash = ?, token_version = token_version + 1, updated_at = ? WHERE id = ?',
                [$newHash, $nowSql, $user->id],
            );

            $revokedAll = $this->db->query(
                'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
                [$nowSql, $user->id],
            );

            $freshRow = $this->db->query(
                'SELECT id, name, email, phone, role, is_active, token_version, created_at FROM users WHERE id = ?',
                [$user->id],
            )->getRowArray();

            if (! is_array($freshRow) || (int) ($freshRow['is_active'] ?? 0) !== 1) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'ACCOUNT_INACTIVE',
                    'Akun Anda sedang dinonaktifkan. Hubungi pengelola toko.',
                    401,
                );
            }

            $freshAuthUser = AuthenticatedUser::fromRow($freshRow);
            $access        = $this->jwtService->issueAccessToken($freshAuthUser);
            $refresh       = $this->jwtService->generateRefreshToken();

            $insertedRefresh = $this->db->table('refresh_tokens')->insert([
                'user_id'    => $freshAuthUser->id,
                'token_hash' => $refresh['hash'],
                'expires_at' => $expiresSql,
                'revoked_at' => null,
                'created_at' => $nowSql,
            ]);

            if ($updatedUser === false || $revokedAll === false || $insertedRefresh === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal memperbarui kata sandi dan merotasi sesi.');
            }

            $this->db->transCommit();
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }

        $this->clearLoginThrottle($user->email);
        Services::notificationService()->revokeAllUserTokens($user->id);

        return [
            'access_token'  => $access['token'],
            'refresh_token' => $refresh['plain'],
            'token_type'    => 'Bearer',
            'expires_in'    => $access['expires_in'],
        ];
    }

    private function assertNotLoginThrottled(string $normalizedEmail): void
    {
        $maxAttempts = max(1, (int) env('AUTH_LOGIN_MAX_ATTEMPTS', 5));
        $now         = time();

        try {
            $record = $this->cache->get(self::loginFailCacheKey($normalizedEmail));
        } catch (Throwable $e) {
            log_message('error', 'Gagal membaca cache throttle login: {message}', [
                'message' => $e->getMessage(),
            ]);

            return;
        }

        if (! is_array($record) || ! isset($record['count'], $record['reset_at'])) {
            return;
        }

        $resetAt = (int) $record['reset_at'];
        if ($resetAt <= $now) {
            return;
        }

        if ((int) $record['count'] >= $maxAttempts) {
            $retryAfter = max(1, $resetAt - $now);

            throw new ApiDomainException(
                'RATE_LIMIT_EXCEEDED',
                "Terlalu banyak percobaan login gagal. Silakan coba lagi dalam {$retryAfter} detik.",
                429,
                null,
                ['Retry-After' => (string) $retryAfter],
            );
        }
    }

    private function recordLoginFailure(string $normalizedEmail): void
    {
        $decaySeconds = max(60, (int) env('AUTH_LOGIN_DECAY_SECONDS', 900));
        $key          = self::loginFailCacheKey($normalizedEmail);
        $now          = time();

        try {
            $record = $this->cache->get($key);

            if (! is_array($record) || ! isset($record['count'], $record['reset_at']) || (int) $record['reset_at'] <= $now) {
                $this->cache->save($key, [
                    'count'    => 1,
                    'reset_at' => $now + $decaySeconds,
                ], $decaySeconds);

                return;
            }

            $ttlRemaining = max(1, (int) $record['reset_at'] - $now);
            $this->cache->save($key, [
                'count'    => (int) $record['count'] + 1,
                'reset_at' => (int) $record['reset_at'],
            ], $ttlRemaining);
        } catch (Throwable $e) {
            log_message('error', 'Gagal mencatat counter gagal login: {message}', [
                'message' => $e->getMessage(),
            ]);
        }
    }

    private function normalizeEmail(string $email): string
    {
        return strtolower(trim($email));
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
