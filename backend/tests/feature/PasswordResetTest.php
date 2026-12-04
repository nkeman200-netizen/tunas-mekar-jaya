<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\RefreshTokenModel;
use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;

final class PasswordResetTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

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

    public function testForgotPasswordReturnsGeneric200ForUnknownAndKnownEmailsWithoutLeakingOtp(): void
    {
        $mailer = $this->createCapturingOtpMailer();
        Services::injectMock('otpMailer', $mailer);

        $unknown = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'belum.terdaftar@example.com',
        ]);
        $unknown->assertStatus(200);
        $unknownJson = $this->decodeJsonResponse($unknown);
        $this->assertSame('success', $unknownJson['status']);
        $this->assertNull($unknownJson['data']);
        $this->assertCount(0, $mailer->sent);

        $user  = $this->createUserFixture();
        $known = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => strtoupper((string) $user['email']),
        ]);

        $known->assertStatus(200);
        $knownBody = (string) $known->response()->getBody();
        $knownJson = $this->decodeJsonResponse($known);
        $this->assertSame('success', $knownJson['status']);
        $this->assertNull($knownJson['data']);

        $this->assertCount(1, $mailer->sent);
        $otp = $mailer->sent[0]['otp'];
        $this->assertMatchesRegularExpression('/^\d{6}$/', $otp);
        $this->assertStringNotContainsString($otp, $knownBody, 'Plaintext OTP HARAM bocor ke respons JSON.');

        $row = db_connect()->table('password_reset_tokens')
            ->where('user_id', (int) $user['id'])
            ->get()
            ->getRowArray();

        $this->assertNotNull($row);
        $this->assertSame(hash('sha256', $otp), $row['otp_hash']);
        $this->assertSame(0, (int) $row['attempts']);
        $this->assertNull($row['used_at']);
    }

    public function testForgotPasswordEnforcesCooldownWindowAndPreventsDuplicateOtp(): void
    {
        $mailer = $this->createCapturingOtpMailer();
        Services::injectMock('otpMailer', $mailer);

        $user = $this->createUserFixture();

        $first = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $user['email'],
        ]);
        $first->assertStatus(200);
        $this->assertCount(1, $mailer->sent);

        // Permintaan kedua dalam jendela cooldown 60 detik (Keputusan 5A): tetap 200 generik, 0 email baru
        $second = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $user['email'],
        ]);
        $second->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($second)['data']);
        $this->assertCount(1, $mailer->sent);

        $otpCount = db_connect()->table('password_reset_tokens')
            ->where('user_id', (int) $user['id'])
            ->countAllResults();
        $this->assertSame(1, $otpCount);
    }

    public function testForgotPasswordReturns503AndCleansUpOtpRowWhenSmtpFails(): void
    {
        $user = $this->createUserFixture();
        Services::injectMock('otpMailer', $this->createFailingOtpMailer('SMTP 550 connection dropped'));

        // Keputusan A2: SMTP gagal -> 503 SERVICE_UNAVAILABLE + baris OTP dihapus (compensating delete)
        $failed = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $user['email'],
        ]);

        $failed->assertStatus(503);
        $failedJson = $this->decodeJsonResponse($failed);
        $this->assertSame('error', $failedJson['status']);
        $this->assertSame('SERVICE_UNAVAILABLE', $failedJson['code']);

        $remainingRows = db_connect()->table('password_reset_tokens')
            ->where('user_id', (int) $user['id'])
            ->countAllResults();
        $this->assertSame(0, $remainingRows, 'Baris OTP gagal kirim wajib dihapus agar user tidak terjebak cooldown 60 detik.');

        // Percobaan ulang segera setelah SMTP pulih wajib langsung sukses 200 (bebas cooldown)
        $healthyMailer = $this->createCapturingOtpMailer();
        Services::injectMock('otpMailer', $healthyMailer);

        $retry = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $user['email'],
        ]);
        $retry->assertStatus(200);
        $this->assertCount(1, $healthyMailer->sent);
    }

    public function testResetPasswordRejectsIllegalOtpFormatsWith422(): void
    {
        $user = $this->createUserFixture();

        $illegalOtps = [
            '-12345',
            '12.345',
            'abcdef',
            '12345',
            123456,
        ];

        foreach ($illegalOtps as $badOtp) {
            $res = $this->postJson('/api/v1/auth/reset-password', [
                'email'        => $user['email'],
                'otp'          => $badOtp,
                'new_password' => 'SandiBaruAman#2026',
            ]);

            $res->assertStatus(422);
            $json = $this->decodeJsonResponse($res);
            $this->assertSame('VALIDATION_ERROR', $json['code']);
            $this->assertArrayHasKey('otp', $json['errors']);
        }
    }

    public function testResetPasswordSucceedsRevokesSessionsInvalidatesOldJwtAndClearsLoginThrottle(): void
    {
        $mailer = $this->createCapturingOtpMailer();
        Services::injectMock('otpMailer', $mailer);

        $user = $this->createUserFixture(['token_version' => 1]);

        // 1. Login untuk memperoleh sesi aktif awal
        $login = $this->postJson('/api/v1/auth/login', [
            'email'    => $user['email'],
            'password' => $user['plain_password'],
        ]);
        $login->assertStatus(200);
        $loginData   = $this->decodeJsonResponse($login)['data'];
        $oldJwt      = (string) $loginData['access_token'];
        $oldRefresh  = (string) $loginData['refresh_token'];

        // 2. Picu throttle login_fail_* hingga terkunci 429
        for ($i = 1; $i <= 5; $i++) {
            $this->postJson('/api/v1/auth/login', [
                'email'    => $user['email'],
                'password' => 'SalahSandi#000',
            ])->assertStatus(401);
        }
        $this->postJson('/api/v1/auth/login', [
            'email'    => $user['email'],
            'password' => $user['plain_password'],
        ])->assertStatus(429);

        // 3. Minta OTP & reset kata sandi
        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $user['email'],
        ])->assertStatus(200);

        $this->assertCount(1, $mailer->sent);
        $otp = $mailer->sent[0]['otp'];

        $reset = $this->postJson('/api/v1/auth/reset-password', [
            'email'        => $user['email'],
            'otp'          => $otp,
            'new_password' => 'SandiResetBaru#2026',
        ]);
        $reset->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($reset)['data']);

        // 4. Verifikasi DB: OTP used_at terisi, token_version naik, 100% refresh_tokens tercabut
        $otpRow = db_connect()->table('password_reset_tokens')
            ->where('user_id', (int) $user['id'])
            ->get()
            ->getRowArray();
        $this->assertNotNull($otpRow['used_at']);

        $updatedUser = (new UserModel())->find((int) $user['id']);
        $this->assertSame(2, (int) $updatedUser['token_version']);

        $refreshRow = (new RefreshTokenModel())
            ->where('token_hash', hash('sha256', $oldRefresh))
            ->first();
        $this->assertNotNull($refreshRow['revoked_at']);

        // 5. Access Token lama wajib langsung ditolak 401 TOKEN_INVALID (Keputusan B2)
        $oldMe = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $oldJwt,
        ]);
        $oldMe->assertStatus(401);
        $this->assertSame('TOKEN_INVALID', $this->decodeJsonResponse($oldMe)['code']);

        // 6. Cache login_fail_* wajib terhapus sehingga user langsung bisa login dengan sandi baru
        $newLogin = $this->postJson('/api/v1/auth/login', [
            'email'    => $user['email'],
            'password' => 'SandiResetBaru#2026',
        ]);
        $newLogin->assertStatus(200);

        // 7. Replay OTP yang sudah dipakai wajib ditolak 422
        $replay = $this->postJson('/api/v1/auth/reset-password', [
            'email'        => $user['email'],
            'otp'          => $otp,
            'new_password' => 'SandiReplayLain#2026',
        ]);
        $replay->assertStatus(422);
    }

    public function testResetPasswordPersistsFailedAttemptsAndBurnsOtpAtFifthWrongAttempt(): void
    {
        $user = $this->createUserFixture();
        $otp  = $this->createOtpFixture((int) $user['id'], '654321');

        for ($attempt = 1; $attempt <= 4; $attempt++) {
            $res = $this->postJson('/api/v1/auth/reset-password', [
                'email'        => $user['email'],
                'otp'          => '000000',
                'new_password' => 'SandiBaruCoba#2026',
            ]);
            $res->assertStatus(422);
            $this->assertArrayHasKey('otp', $this->decodeJsonResponse($res)['errors']);

            $row = db_connect()->table('password_reset_tokens')->where('id', $otp['id'])->get()->getRowArray();
            $this->assertSame($attempt, (int) $row['attempts'], 'Penghitung attempts wajib persisten (anti-rollback).');
            $this->assertNull($row['used_at']);
        }

        // Percobaan salah ke-5 menghanguskan OTP (used_at terisi)
        $fifth = $this->postJson('/api/v1/auth/reset-password', [
            'email'        => $user['email'],
            'otp'          => '000000',
            'new_password' => 'SandiBaruCoba#2026',
        ]);
        $fifth->assertStatus(422);

        $burnedRow = db_connect()->table('password_reset_tokens')->where('id', $otp['id'])->get()->getRowArray();
        $this->assertSame(5, (int) $burnedRow['attempts']);
        $this->assertNotNull($burnedRow['used_at'], 'OTP wajib hangus pada kesalahan ke-5.');

        // Bahkan dengan OTP asli, percobaan ke-6 wajib tetap ditolak 422
        $sixthWithCorrectOtp = $this->postJson('/api/v1/auth/reset-password', [
            'email'        => $user['email'],
            'otp'          => '654321',
            'new_password' => 'SandiBaruCoba#2026',
        ]);
        $sixthWithCorrectOtp->assertStatus(422);
    }

    public function testResetPasswordRejectsExpiredOtpAndMarksItUsed(): void
    {
        $user = $this->createUserFixture();
        $otp  = $this->createOtpFixture((int) $user['id'], '112233', [
            'expires_at' => date('Y-m-d H:i:s', time() - 60),
        ]);

        $res = $this->postJson('/api/v1/auth/reset-password', [
            'email'        => $user['email'],
            'otp'          => '112233',
            'new_password' => 'SandiBaruExpired#2026',
        ]);

        $res->assertStatus(422);
        $this->assertArrayHasKey('otp', $this->decodeJsonResponse($res)['errors']);

        $row = db_connect()->table('password_reset_tokens')->where('id', $otp['id'])->get()->getRowArray();
        $this->assertNotNull($row['used_at']);
    }
}
