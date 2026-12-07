<?php

declare(strict_types=1);

namespace Tests\Support;

use App\DTO\AuthenticatedUser;
use App\Models\PasswordResetTokenModel;
use App\Models\RefreshTokenModel;
use App\Models\UserModel;
use App\Services\Mail\OtpMailerInterface;
use CodeIgniter\Test\TestResponse;
use Config\Services;
use Faker\Factory;
use Faker\Generator;
use RuntimeException;

/**
 * Shared fixture & environment isolation helper for Auth / OTP / RBAC Strict TDD suites.
 * Uses Faker + deterministic factories instead of hardcoded ad-hoc test rows.
 */
trait AuthTestFixtureTrait
{
    private const TEST_JWT_SECRET = 'tunas-mekar-jaya-phpunit-secret-key-2026-deterministic-64chars!!';

    /** @var list<string> */
    private const MANAGED_ENV_KEYS = [
        'JWT_SECRET',
        'JWT_ACCESS_TTL',
        'JWT_REFRESH_TTL',
        'MAIL_DRIVER',
        'OTP_TTL_MINUTES',
        'OTP_MAX_ATTEMPTS',
        'OTP_COOLDOWN_SECONDS',
        'AUTH_LOGIN_MAX_ATTEMPTS',
        'AUTH_LOGIN_DECAY_SECONDS',
        'SEED_DEFAULT_PASSWORD',
        'FCM_DRIVER',
    ];

    /** @var array<string, string|null> */
    private array $previousAuthEnv = [];

    private ?Generator $authFaker = null;

    protected function initAuthTestEnvironment(): void
    {
        $this->previousAuthEnv = [];
        foreach (self::MANAGED_ENV_KEYS as $key) {
            $existing                    = getenv($key);
            $this->previousAuthEnv[$key] = $existing === false ? null : $existing;
        }

        $this->setTestEnv('JWT_SECRET', self::TEST_JWT_SECRET);
        $this->setTestEnv('JWT_ACCESS_TTL', '900');
        $this->setTestEnv('JWT_REFRESH_TTL', '604800');
        $this->setTestEnv('MAIL_DRIVER', 'log');
        $this->setTestEnv('OTP_TTL_MINUTES', '10');
        $this->setTestEnv('OTP_MAX_ATTEMPTS', '5');
        $this->setTestEnv('OTP_COOLDOWN_SECONDS', '60');
        $this->setTestEnv('AUTH_LOGIN_MAX_ATTEMPTS', '5');
        $this->setTestEnv('AUTH_LOGIN_DECAY_SECONDS', '900');
        $this->setTestEnv('FCM_DRIVER', 'null');
        $this->setTestEnv('SEED_DEFAULT_PASSWORD', 'TunasMekarTest#2026!');

        Services::resetSingle('response');
        Services::resetSingle('authContext');
        Services::resetSingle('jwtService');
        Services::resetSingle('otpMailer');
        Services::resetSingle('fcmGateway');
        Services::resetSingle('notificationService');
        Services::resetSingle('authService');
        Services::resetSingle('passwordResetService');
        Services::cache()->clean();
        $_SERVER['REMOTE_ADDR'] = '127.0.0.1';
    }

    protected function restoreAuthTestEnvironment(): void
    {
        foreach ($this->previousAuthEnv as $key => $value) {
            $this->setTestEnv($key, $value);
        }

        $this->previousAuthEnv = [];

        Services::resetSingle('authContext');
        Services::resetSingle('jwtService');
        Services::resetSingle('otpMailer');
        Services::resetSingle('fcmGateway');
        Services::resetSingle('notificationService');
        Services::resetSingle('authService');
        Services::resetSingle('passwordResetService');
        Services::resetSingle('response');
    }

    protected function setTestEnv(string $key, ?string $value): void
    {
        if ($value === null) {
            putenv($key);
            unset($_ENV[$key], $_SERVER[$key]);

            return;
        }

        putenv($key . '=' . $value);
        $_ENV[$key]    = $value;
        $_SERVER[$key] = $value;
    }

    protected function authFaker(): Generator
    {
        if ($this->authFaker === null) {
            $this->authFaker = Factory::create('id_ID');
        }

        return $this->authFaker;
    }

    /**
     * @param array<string, mixed> $overrides
     *
     * @return array<string, mixed>
     */
    protected function createUserFixture(array $overrides = []): array
    {
        $faker         = $this->authFaker();
        $plainPassword = (string) ($overrides['plain_password'] ?? 'RahasiaBunga#2026');
        unset($overrides['plain_password']);

        $hashAlgo = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
        $email    = strtolower(trim((string) ($overrides['email'] ?? $faker->unique()->safeEmail())));

        $data = array_merge([
            'name'          => $faker->name(),
            'email'         => $email,
            'phone'         => '62812' . $faker->numerify('########'),
            'password_hash' => password_hash($plainPassword, $hashAlgo),
            'role'          => 'customer',
            'is_active'     => 1,
            'token_version' => 1,
        ], $overrides);

        $userModel = new UserModel();
        $id        = $userModel->insert($data, true);
        if (! is_int($id) && ! is_numeric($id)) {
            throw new RuntimeException('Gagal membuat fixture user uji.');
        }

        $row = $userModel->find((int) $id);
        if (! is_array($row)) {
            throw new RuntimeException('Fixture user tidak ditemukan setelah insert.');
        }

        $row['plain_password'] = $plainPassword;

        return $row;
    }

    /**
     * @param array<string, mixed> $overrides
     *
     * @return array{id: int, user_id: int, plain: string, hash: string, expires_at: string, revoked_at: ?string}
     */
    protected function createRefreshTokenFixture(int $userId, array $overrides = []): array
    {
        $plain = (string) ($overrides['plain'] ?? bin2hex(random_bytes(32)));
        unset($overrides['plain']);

        $hash = hash('sha256', $plain);
        $now  = time();

        $data = array_merge([
            'user_id'    => $userId,
            'token_hash' => $hash,
            'expires_at' => date('Y-m-d H:i:s', $now + 604800),
            'revoked_at' => null,
        ], $overrides);

        $model = new RefreshTokenModel();
        $id    = (int) $model->insert($data, true);

        return [
            'id'         => $id,
            'user_id'    => $userId,
            'plain'      => $plain,
            'hash'       => $hash,
            'expires_at' => (string) $data['expires_at'],
            'revoked_at' => $data['revoked_at'] === null ? null : (string) $data['revoked_at'],
        ];
    }

    /**
     * @param array<string, mixed> $overrides
     *
     * @return array{id: int, user_id: int, otp: string, otp_hash: string, expires_at: string}
     */
    protected function createOtpFixture(int $userId, ?string $plainOtp = null, array $overrides = []): array
    {
        $otp     = $plainOtp ?? str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        $otpHash = hash('sha256', $otp);
        $now     = time();

        $data = array_merge([
            'user_id'    => $userId,
            'otp_hash'   => $otpHash,
            'attempts'   => 0,
            'expires_at' => date('Y-m-d H:i:s', $now + 600),
            'used_at'    => null,
        ], $overrides);

        $model = new PasswordResetTokenModel();
        $id    = (int) $model->insert($data, true);

        return [
            'id'         => $id,
            'user_id'    => $userId,
            'otp'        => $otp,
            'otp_hash'   => $otpHash,
            'expires_at' => (string) $data['expires_at'],
        ];
    }

    /**
     * @param array<string, mixed> $userRow
     */
    protected function issueJwtForUserRow(array $userRow): string
    {
        $user   = AuthenticatedUser::fromRow($userRow);
        $issued = Services::jwtService()->issueAccessToken($user);

        return $issued['token'];
    }

    /**
     * In-memory fake OtpMailerInterface to capture delivered OTP codes deterministically.
     */
    protected function createCapturingOtpMailer(): object
    {
        return new class () implements OtpMailerInterface {
            /** @var list<array{email: string, name: string, otp: string, ttl_minutes: int}> */
            public array $sent = [];

            public function sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void
            {
                $this->sent[] = [
                    'email'       => $recipientEmail,
                    'name'        => $recipientName,
                    'otp'         => $otp,
                    'ttl_minutes' => $ttlMinutes,
                ];
            }
        };
    }

    /**
     * Failing fake OtpMailerInterface to test Decision A2 (Fail-Loud 503 + compensating delete).
     */
    protected function createFailingOtpMailer(string $message = 'SMTP connection refused'): object
    {
        return new class ($message) implements OtpMailerInterface {
            public function __construct(private readonly string $errorMessage)
            {
            }

            public function sendOtp(string $recipientEmail, string $recipientName, string $otp, int $ttlMinutes): void
            {
                throw new RuntimeException($this->errorMessage);
            }
        };
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    protected function postJson(string $path, array $payload, array $headers = []): TestResponse
    {
        return $this->postRawJson($path, json_encode($payload, JSON_THROW_ON_ERROR), $headers);
    }

    /**
     * @param array<string, string> $headers
     */
    protected function postRawJson(string $path, string $rawBody, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody($rawBody)
            ->call('POST', $path);
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    protected function putJson(string $path, array $payload, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->call('PUT', $path);
    }

    /**
     * @param array<string, string> $headers
     */
    protected function getJson(string $path, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody('')
            ->call('GET', $path);
    }

    /**
     * @return array<string, mixed>
     */
    protected function decodeJsonResponse(TestResponse $result): array
    {
        $body = (string) $result->response()->getBody();
        /** @var array<string, mixed> $decoded */
        $decoded = json_decode($body, true, 512, JSON_THROW_ON_ERROR);

        return $decoded;
    }
}
