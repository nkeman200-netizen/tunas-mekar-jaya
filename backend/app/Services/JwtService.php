<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use Firebase\JWT\ExpiredException;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use RuntimeException;
use Throwable;

final class JwtService
{
    private const ISSUER        = 'tunas-mekar-jaya-api';
    private const ALGORITHM     = 'HS256';
    private const ALLOWED_ROLES = ['customer', 'staff', 'owner'];

    /**
     * @return array{token: string, expires_in: int}
     */
    public function issueAccessToken(AuthenticatedUser $user): array
    {
        $secret = $this->resolveSecret();
        $ttl    = $this->accessTtl();
        $now    = time();

        $payload = [
            'iss'  => self::ISSUER,
            'iat'  => $now,
            'exp'  => $now + $ttl,
            'sub'  => (string) $user->id,
            'role' => $user->role,
            'tv'   => $user->tokenVersion,
        ];

        return [
            'token'      => JWT::encode($payload, $secret, self::ALGORITHM),
            'expires_in' => $ttl,
        ];
    }

    /**
     * @return array{sub: int, role: string, tv: int}
     */
    public function decodeAccessToken(string $jwt): array
    {
        $secret = $this->resolveSecret();

        if (trim($jwt) === '') {
            throw new ApiDomainException('TOKEN_INVALID', 'Token akses tidak valid.', 401);
        }

        try {
            $decoded = JWT::decode($jwt, new Key($secret, self::ALGORITHM));
        } catch (ExpiredException) {
            throw new ApiDomainException(
                'TOKEN_EXPIRED',
                'Token akses sudah kedaluwarsa. Silakan perbarui sesi Anda.',
                401,
            );
        } catch (Throwable) {
            throw new ApiDomainException('TOKEN_INVALID', 'Token akses tidak valid.', 401);
        }

        $iss    = $decoded->iss ?? null;
        $subRaw = $decoded->sub ?? null;
        $role   = $decoded->role ?? null;
        $tv     = $decoded->tv ?? null;

        if (
            $iss !== self::ISSUER
            || (! is_string($subRaw) && ! is_int($subRaw))
            || ! ctype_digit((string) $subRaw)
            || (int) $subRaw <= 0
            || ! is_string($role)
            || ! in_array($role, self::ALLOWED_ROLES, true)
            || ! is_int($tv)
            || $tv < 1
        ) {
            throw new ApiDomainException('TOKEN_INVALID', 'Token akses tidak valid.', 401);
        }

        return [
            'sub'  => (int) $subRaw,
            'role' => $role,
            'tv'   => $tv,
        ];
    }

    /**
     * @return array{plain: string, hash: string}
     */
    public function generateRefreshToken(): array
    {
        $plain = bin2hex(random_bytes(32));

        return [
            'plain' => $plain,
            'hash'  => hash('sha256', $plain),
        ];
    }

    public function refreshTtl(): int
    {
        $raw = (int) env('JWT_REFRESH_TTL', 604800);

        return $raw > 0 ? $raw : 604800;
    }

    public function accessTtl(): int
    {
        $raw = (int) env('JWT_ACCESS_TTL', 900);

        return $raw > 0 ? $raw : 900;
    }

    private function resolveSecret(): string
    {
        $secret = trim((string) env('JWT_SECRET', ''));

        if (
            $secret === ''
            || str_starts_with($secret, 'REPLACE_WITH_')
            || strlen($secret) < 32
        ) {
            throw new RuntimeException(
                'JWT_SECRET wajib dikonfigurasi dengan minimal 32 karakter acak dan bukan placeholder.'
            );
        }

        return $secret;
    }
}
