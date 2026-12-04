<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use App\Services\JwtService;
use CodeIgniter\Test\CIUnitTestCase;
use DateTimeImmutable;
use DateTimeInterface;
use Firebase\JWT\JWT;
use RuntimeException;
use Tests\Support\AuthTestFixtureTrait;

final class JwtServiceTest extends CIUnitTestCase
{
    use AuthTestFixtureTrait;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
    }

    protected function tearDown(): void
    {
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    private function makeSampleUser(int $id = 42, string $role = 'customer', int $tokenVersion = 2): AuthenticatedUser
    {
        return new AuthenticatedUser(
            id: $id,
            name: 'Siti Flora',
            email: 'siti@tunasmekarjaya.local',
            phone: '6281234567890',
            role: $role,
            isActive: true,
            tokenVersion: $tokenVersion,
            createdAt: '2026-12-04 10:00:00',
        );
    }

    public function testIssueAndDecodeAccessTokenReturnsExpectedClaims(): void
    {
        $service = new JwtService();
        $user    = $this->makeSampleUser(42, 'staff', 3);

        $issued = $service->issueAccessToken($user);

        $this->assertArrayHasKey('token', $issued);
        $this->assertArrayHasKey('expires_in', $issued);
        $this->assertSame(900, $issued['expires_in']);

        $parts = explode('.', $issued['token']);
        $this->assertCount(3, $parts, 'Access token wajib berformat JWT 3 segmen.');

        $rawPayload = json_decode(
            (string) base64_decode(strtr($parts[1], '-_', '+/'), true),
            true,
            512,
            JSON_THROW_ON_ERROR,
        );

        $this->assertSame('tunas-mekar-jaya-api', $rawPayload['iss']);
        $this->assertSame('42', $rawPayload['sub']);
        $this->assertSame('staff', $rawPayload['role']);
        $this->assertSame(3, $rawPayload['tv']);
        $this->assertSame(900, $rawPayload['exp'] - $rawPayload['iat']);

        $claims = $service->decodeAccessToken($issued['token']);

        $this->assertSame(42, $claims['sub']);
        $this->assertSame('staff', $claims['role']);
        $this->assertSame(3, $claims['tv']);
    }

    public function testFailClosedWhenJwtSecretMissingPlaceholderOrTooShort(): void
    {
        $invalidSecrets = [
            '',
            'REPLACE_WITH_RANDOM_64_CHAR_SECRET_KEY',
            'too-short-secret-under-32',
        ];

        $user = $this->makeSampleUser();

        foreach ($invalidSecrets as $secret) {
            $this->setTestEnv('JWT_SECRET', $secret);
            $service = new JwtService();

            try {
                $service->issueAccessToken($user);
                $this->fail("JwtService::issueAccessToken wajib fail-closed untuk secret '{$secret}'.");
            } catch (RuntimeException $e) {
                $this->assertNotInstanceOf(ApiDomainException::class, $e);
            }

            try {
                $service->decodeAccessToken('a.b.c');
                $this->fail("JwtService::decodeAccessToken wajib fail-closed untuk secret '{$secret}'.");
            } catch (RuntimeException $e) {
                $this->assertNotInstanceOf(ApiDomainException::class, $e);
            }
        }
    }

    public function testDecodeThrowsTokenExpiredForExpiredJwt(): void
    {
        $secret = (string) getenv('JWT_SECRET');
        $now    = time();

        $expiredJwt = JWT::encode([
            'iss'  => 'tunas-mekar-jaya-api',
            'iat'  => $now - 120,
            'exp'  => $now - 10,
            'sub'  => '42',
            'role' => 'customer',
            'tv'   => 1,
        ], $secret, 'HS256');

        $service = new JwtService();

        try {
            $service->decodeAccessToken($expiredJwt);
            $this->fail('Token kedaluwarsa wajib melempar ApiDomainException(TOKEN_EXPIRED).');
        } catch (ApiDomainException $e) {
            $this->assertSame(401, $e->getStatusCode());
            $this->assertSame('TOKEN_EXPIRED', $e->getErrorCode());
        }
    }

    public function testDecodeThrowsTokenInvalidForTamperedSignatureWrongIssuerBadSubOrInvalidTokenVersion(): void
    {
        $secret  = (string) getenv('JWT_SECRET');
        $now     = time();
        $service = new JwtService();
        $valid   = $service->issueAccessToken($this->makeSampleUser())['token'];

        $invalidTokens = [
            'malformed' => 'bukan-jwt-sama-sekali',
            'tampered'  => $valid . 'tampered',
            'wrong_iss' => JWT::encode([
                'iss'  => 'other-issuer',
                'iat'  => $now,
                'exp'  => $now + 900,
                'sub'  => '42',
                'role' => 'customer',
                'tv'   => 1,
            ], $secret, 'HS256'),
            'non_digit_sub' => JWT::encode([
                'iss'  => 'tunas-mekar-jaya-api',
                'iat'  => $now,
                'exp'  => $now + 900,
                'sub'  => 'abc',
                'role' => 'customer',
                'tv'   => 1,
            ], $secret, 'HS256'),
            'zero_sub' => JWT::encode([
                'iss'  => 'tunas-mekar-jaya-api',
                'iat'  => $now,
                'exp'  => $now + 900,
                'sub'  => '0',
                'role' => 'customer',
                'tv'   => 1,
            ], $secret, 'HS256'),
            'invalid_tv' => JWT::encode([
                'iss'  => 'tunas-mekar-jaya-api',
                'iat'  => $now,
                'exp'  => $now + 900,
                'sub'  => '42',
                'role' => 'customer',
                'tv'   => 0,
            ], $secret, 'HS256'),
            'missing_tv' => JWT::encode([
                'iss'  => 'tunas-mekar-jaya-api',
                'iat'  => $now,
                'exp'  => $now + 900,
                'sub'  => '42',
                'role' => 'customer',
            ], $secret, 'HS256'),
        ];

        foreach ($invalidTokens as $case => $token) {
            try {
                $service->decodeAccessToken($token);
                $this->fail("Kasus '{$case}' wajib melempar ApiDomainException(TOKEN_INVALID).");
            } catch (ApiDomainException $e) {
                $this->assertSame(401, $e->getStatusCode(), "Status HTTP kasus '{$case}' harus 401.");
                $this->assertSame('TOKEN_INVALID', $e->getErrorCode(), "Kode error kasus '{$case}' harus TOKEN_INVALID.");
            }
        }
    }

    public function testGenerateRefreshTokenReturnsRandomHexPlainAndMatchingSha256Hash(): void
    {
        $service = new JwtService();
        $first   = $service->generateRefreshToken();
        $second  = $service->generateRefreshToken();

        $this->assertSame(64, strlen($first['plain']));
        $this->assertTrue(ctype_xdigit($first['plain']));
        $this->assertSame(hash('sha256', $first['plain']), $first['hash']);
        $this->assertNotSame($first['plain'], $second['plain']);
        $this->assertNotSame($first['hash'], $second['hash']);
    }

    public function testAuthenticatedUserToPublicArraySanitizesSensitiveFieldsAndFormatsIso8601(): void
    {
        $user = AuthenticatedUser::fromRow([
            'id'            => '15',
            'name'          => 'Budi Santoso',
            'email'         => 'budi@example.com',
            'phone'         => '6281200001234',
            'password_hash' => '$argon2id$should-never-leak',
            'role'          => 'customer',
            'is_active'     => '1',
            'token_version' => '4',
            'created_at'    => '2026-12-04 08:30:00',
        ]);

        $public = $user->toPublicArray();

        $this->assertSame(15, $public['id']);
        $this->assertSame('Budi Santoso', $public['name']);
        $this->assertSame('budi@example.com', $public['email']);
        $this->assertSame('6281200001234', $public['phone']);
        $this->assertSame('customer', $public['role']);
        $this->assertTrue($public['is_active']);
        $this->assertArrayNotHasKey('password_hash', $public);
        $this->assertArrayNotHasKey('token_version', $public);
        $this->assertNotFalse(
            DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, (string) $public['created_at']),
            'created_at wajib berformat ISO-8601 (DATE_ATOM).',
        );
    }
}
