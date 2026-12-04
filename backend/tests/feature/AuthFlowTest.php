<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Database\Seeds\UserSeeder;
use App\Models\RefreshTokenModel;
use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use DateTimeImmutable;
use DateTimeInterface;
use Tests\Support\AuthTestFixtureTrait;

final class AuthFlowTest extends CIUnitTestCase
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

    public function testRegisterCreatesCustomerAutoLoginSanitizesFieldsAndSetsNoStoreHeaders(): void
    {
        $result = $this->postJson('/api/v1/auth/register', [
            'name'          => 'Dewi Anggrek',
            'email'         => '  Dewi.Anggrek@Example.COM  ',
            'password'      => 'MekarIndah#2026',
            'phone'         => '6281299990001',
            'role'          => 'owner',
            'is_active'     => 0,
            'token_version' => 99,
        ]);

        $result->assertStatus(201);
        $this->assertStringContainsString('no-store', strtolower($result->response()->getHeaderLine('Cache-Control')));
        $this->assertSame('no-cache', strtolower($result->response()->getHeaderLine('Pragma')));

        $json = $this->decodeJsonResponse($result);
        $this->assertSame('success', $json['status']);
        $this->assertSame('Bearer', $json['data']['token_type']);
        $this->assertSame(900, $json['data']['expires_in']);
        $this->assertNotEmpty($json['data']['access_token']);
        $this->assertNotEmpty($json['data']['refresh_token']);

        $user = $json['data']['user'];
        $this->assertSame('Dewi Anggrek', $user['name']);
        $this->assertSame('dewi.anggrek@example.com', $user['email']);
        $this->assertSame('6281299990001', $user['phone']);
        $this->assertSame('customer', $user['role'], 'Server wajib memaksa role=customer (Anti-Spoofing).');
        $this->assertTrue($user['is_active']);
        $this->assertArrayNotHasKey('password_hash', $user);
        $this->assertArrayNotHasKey('token_version', $user);
        $this->assertNotFalse(
            DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, (string) $user['created_at']),
            'created_at wajib ISO-8601 (DATE_ATOM).',
        );

        $savedUser = (new UserModel())->where('email', 'dewi.anggrek@example.com')->first();
        $this->assertNotNull($savedUser);
        $this->assertSame('customer', $savedUser['role']);
        $this->assertSame(1, (int) $savedUser['is_active']);
        $this->assertSame(1, (int) $savedUser['token_version']);
        $this->assertTrue(password_verify('MekarIndah#2026', (string) $savedUser['password_hash']));

        $savedRefresh = (new RefreshTokenModel())
            ->where('token_hash', hash('sha256', (string) $json['data']['refresh_token']))
            ->first();
        $this->assertNotNull($savedRefresh);
        $this->assertSame((int) $savedUser['id'], (int) $savedRefresh['user_id']);
        $this->assertNull($savedRefresh['revoked_at']);
    }

    public function testRegisterRejectsDuplicateEmailCaseInsensitivelyWith422(): void
    {
        $this->createUserFixture(['email' => 'pembeli.unik@example.com']);

        $result = $this->postJson('/api/v1/auth/register', [
            'name'     => 'Duplikat Pembeli',
            'email'    => '  PEMBELI.UNIK@Example.com ',
            'password' => 'SandiAman#2026',
        ]);

        $result->assertStatus(422);
        $json = $this->decodeJsonResponse($result);
        $this->assertSame('error', $json['status']);
        $this->assertSame('VALIDATION_ERROR', $json['code']);
        $this->assertIsArray($json['errors']);
        $this->assertArrayHasKey('email', $json['errors']);
    }

    public function testRegisterRejectsMalformedJsonWith400AndNonStringTypesWith422(): void
    {
        $malformed = $this->postRawJson('/api/v1/auth/register', '{"name": "Rusak",');
        $malformed->assertStatus(400);
        $malformedJson = $this->decodeJsonResponse($malformed);
        $this->assertSame('error', $malformedJson['status']);
        $this->assertSame('BAD_REQUEST', $malformedJson['code']);

        $nonString = $this->postJson('/api/v1/auth/register', [
            'name'     => ['bukan-string'],
            'email'    => 12345,
            'password' => 12345678,
        ]);
        $nonString->assertStatus(422);
        $nonStringJson = $this->decodeJsonResponse($nonString);
        $this->assertSame('error', $nonStringJson['status']);
        $this->assertSame('VALIDATION_ERROR', $nonStringJson['code']);
        $this->assertIsArray($nonStringJson['errors']);

        // Anti-bypass permit_empty CI4: phone=[] dan phone=false wajib 422 (bukan crash 500)
        foreach ([[], false] as $badPhone) {
            $phoneRes = $this->postJson('/api/v1/auth/register', [
                'name'     => 'Pembeli Valid',
                'email'    => 'phone.check@example.com',
                'password' => 'SandiAman#2026',
                'phone'    => $badPhone,
            ]);
            $phoneRes->assertStatus(422);
            $phoneJson = $this->decodeJsonResponse($phoneRes);
            $this->assertSame('VALIDATION_ERROR', $phoneJson['code']);
            $this->assertArrayHasKey('phone', $phoneJson['errors']);
        }

        // Anti-bypass trim & CRLF injection pada name
        foreach ([' a ', "Budi\r\nInjected"] as $badName) {
            $nameRes = $this->postJson('/api/v1/auth/register', [
                'name'     => $badName,
                'email'    => 'name.check@example.com',
                'password' => 'SandiAman#2026',
            ]);
            $nameRes->assertStatus(422);
            $nameJson = $this->decodeJsonResponse($nameRes);
            $this->assertSame('VALIDATION_ERROR', $nameJson['code']);
            $this->assertArrayHasKey('name', $nameJson['errors']);
        }
    }

    public function testLoginSucceedsForCustomerStaffAndOwner(): void
    {
        $this->seed(UserSeeder::class);
        $customer = $this->createUserFixture(['role' => 'customer']);

        $cases = [
            ['email' => (string) $customer['email'], 'password' => (string) $customer['plain_password'], 'role' => 'customer'],
            ['email' => 'staff@tunasmekarjaya.local', 'password' => 'TunasMekarTest#2026!', 'role' => 'staff'],
            ['email' => 'owner@tunasmekarjaya.local', 'password' => 'TunasMekarTest#2026!', 'role' => 'owner'],
        ];

        foreach ($cases as $case) {
            $result = $this->postJson('/api/v1/auth/login', [
                'email'    => $case['email'],
                'password' => $case['password'],
            ]);

            $result->assertStatus(200);
            $this->assertStringContainsString('no-store', strtolower($result->response()->getHeaderLine('Cache-Control')));

            $json = $this->decodeJsonResponse($result);
            $this->assertSame('success', $json['status']);
            $this->assertSame($case['role'], $json['data']['user']['role']);
            $this->assertSame('Bearer', $json['data']['token_type']);
            $this->assertNotEmpty($json['data']['access_token']);
            $this->assertNotEmpty($json['data']['refresh_token']);
            $this->assertArrayNotHasKey('password_hash', $json['data']['user']);
            $this->assertArrayNotHasKey('token_version', $json['data']['user']);
        }
    }

    public function testLoginRejectsInvalidCredentialsInactiveAccountAndOverlongPassword(): void
    {
        $activeUser   = $this->createUserFixture(['is_active' => 1]);
        $inactiveUser = $this->createUserFixture(['is_active' => 0]);

        $wrongPass = $this->postJson('/api/v1/auth/login', [
            'email'    => $activeUser['email'],
            'password' => 'SalahSandi#2026',
        ]);
        $wrongPass->assertStatus(401);
        $this->assertSame('INVALID_CREDENTIALS', $this->decodeJsonResponse($wrongPass)['code']);

        $unknownEmail = $this->postJson('/api/v1/auth/login', [
            'email'    => 'tidak.terdaftar@example.com',
            'password' => 'SandiBebas#2026',
        ]);
        $unknownEmail->assertStatus(401);
        $this->assertSame('INVALID_CREDENTIALS', $this->decodeJsonResponse($unknownEmail)['code']);

        $inactive = $this->postJson('/api/v1/auth/login', [
            'email'    => $inactiveUser['email'],
            'password' => $inactiveUser['plain_password'],
        ]);
        $inactive->assertStatus(401);
        $this->assertSame('ACCOUNT_INACTIVE', $this->decodeJsonResponse($inactive)['code']);

        // Anti Argon2id DoS: login password > 72 karakter ditolak 422
        $tooLong = $this->postJson('/api/v1/auth/login', [
            'email'    => $activeUser['email'],
            'password' => str_repeat('a', 73),
        ]);
        $tooLong->assertStatus(422);
        $tooLongJson = $this->decodeJsonResponse($tooLong);
        $this->assertSame('VALIDATION_ERROR', $tooLongJson['code']);
        $this->assertArrayHasKey('password', $tooLongJson['errors']);
    }

    public function testLoginThrottlesRepeatedFailuresPerEmailAndDoesNotLeakRetryAfterHeader(): void
    {
        $victim    = $this->createUserFixture();
        $otherUser = $this->createUserFixture();

        for ($attempt = 1; $attempt <= 5; $attempt++) {
            $res = $this->postJson('/api/v1/auth/login', [
                'email'    => $victim['email'],
                'password' => 'SalahTerus#2026',
            ]);
            $res->assertStatus(401);
        }

        $throttled = $this->postJson('/api/v1/auth/login', [
            'email'    => $victim['email'],
            'password' => $victim['plain_password'],
        ]);

        $throttled->assertStatus(429);
        $this->assertGreaterThanOrEqual(1, (int) $throttled->response()->getHeaderLine('Retry-After'));
        $this->assertSame('RATE_LIMIT_EXCEEDED', $this->decodeJsonResponse($throttled)['code']);

        // Request berikutnya untuk akun berbeda dalam test yang sama tidak boleh mewarisi header Retry-After
        $cleanLogin = $this->postJson('/api/v1/auth/login', [
            'email'    => $otherUser['email'],
            'password' => $otherUser['plain_password'],
        ]);

        $cleanLogin->assertStatus(200);
        $this->assertSame('', $cleanLogin->response()->getHeaderLine('Retry-After'));
    }

    public function testRefreshRotatesTokenAtomicallyAndRejectsUnknownExpiredOrInactive(): void
    {
        $user         = $this->createUserFixture();
        $validToken   = $this->createRefreshTokenFixture((int) $user['id']);
        $expiredToken = $this->createRefreshTokenFixture((int) $user['id'], [
            'expires_at' => date('Y-m-d H:i:s', time() - 120),
        ]);

        $rotated = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $validToken['plain'],
        ]);

        $rotated->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($rotated->response()->getHeaderLine('Cache-Control')));

        $rotatedJson = $this->decodeJsonResponse($rotated);
        $this->assertSame('success', $rotatedJson['status']);
        $this->assertNotSame($validToken['plain'], $rotatedJson['data']['refresh_token']);
        $this->assertSame('Bearer', $rotatedJson['data']['token_type']);

        $oldRow = (new RefreshTokenModel())->find($validToken['id']);
        $this->assertNotNull($oldRow['revoked_at'], 'Refresh token lama wajib ditandai revoked_at setelah rotasi.');

        $newRow = (new RefreshTokenModel())
            ->where('token_hash', hash('sha256', (string) $rotatedJson['data']['refresh_token']))
            ->first();
        $this->assertNotNull($newRow);
        $this->assertNull($newRow['revoked_at']);

        $expiredRes = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $expiredToken['plain'],
        ]);
        $expiredRes->assertStatus(401);
        $this->assertSame('REFRESH_TOKEN_INVALID', $this->decodeJsonResponse($expiredRes)['code']);

        $unknownRes = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => bin2hex(random_bytes(32)),
        ]);
        $unknownRes->assertStatus(401);
        $this->assertSame('REFRESH_TOKEN_INVALID', $this->decodeJsonResponse($unknownRes)['code']);

        // User nonaktif saat refresh: tolak 401 ACCOUNT_INACTIVE & cabut token tersebut
        $inactiveUser  = $this->createUserFixture(['is_active' => 0]);
        $inactiveToken = $this->createRefreshTokenFixture((int) $inactiveUser['id']);
        $inactiveRes   = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $inactiveToken['plain'],
        ]);
        $inactiveRes->assertStatus(401);
        $this->assertSame('ACCOUNT_INACTIVE', $this->decodeJsonResponse($inactiveRes)['code']);
        $this->assertNotNull((new RefreshTokenModel())->find($inactiveToken['id'])['revoked_at']);
    }

    public function testRefreshStrictReuseDetectionRevokesAllActiveSessionsEvenWhenReusedTokenExpired(): void
    {
        $user         = $this->createUserFixture();
        $deviceAToken = $this->createRefreshTokenFixture((int) $user['id']);
        $deviceBToken = $this->createRefreshTokenFixture((int) $user['id']);

        // Device A melakukan rotasi sah: T1 -> T2
        $firstRotate = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $deviceAToken['plain'],
        ]);
        $firstRotate->assertStatus(200);
        $firstRotateData = $this->decodeJsonResponse($firstRotate)['data'];
        $t2Plain         = (string) $firstRotateData['refresh_token'];
        $compromisedJwt  = (string) $firstRotateData['access_token'];

        // Penyerang memutar ulang T1 yang sudah dicabut
        $reused = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $deviceAToken['plain'],
        ]);
        $reused->assertStatus(401);
        $this->assertSame('REFRESH_TOKEN_REUSED', $this->decodeJsonResponse($reused)['code']);

        // 100% sesi aktif milik user (termasuk T2 dan Device B) wajib ikut dicabut!
        $activeRemaining = (new RefreshTokenModel())
            ->where('user_id', (int) $user['id'])
            ->where('revoked_at', null)
            ->countAllResults();
        $this->assertSame(0, $activeRemaining);
        $this->assertNotNull((new RefreshTokenModel())->where('token_hash', hash('sha256', $t2Plain))->first()['revoked_at']);
        $this->assertNotNull((new RefreshTokenModel())->find($deviceBToken['id'])['revoked_at']);

        // Keputusan B2: Access Token terkompromi langsung ditolak 401 TOKEN_INVALID (token_version naik +1)
        $reusedMe = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $compromisedJwt,
        ]);
        $reusedMe->assertStatus(401);
        $this->assertSame('TOKEN_INVALID', $this->decodeJsonResponse($reusedMe)['code']);

        // Kasus tepi: token yang SUDAH revoked sekaligus SUDAH expired tetap memicu REFRESH_TOKEN_REUSED
        $newLegitSession = $this->createRefreshTokenFixture((int) $user['id']);
        $revokedExpired  = $this->createRefreshTokenFixture((int) $user['id'], [
            'expires_at' => date('Y-m-d H:i:s', time() - 3600),
            'revoked_at' => date('Y-m-d H:i:s', time() - 7200),
        ]);

        $reusedExpired = $this->postJson('/api/v1/auth/refresh', [
            'refresh_token' => $revokedExpired['plain'],
        ]);
        $reusedExpired->assertStatus(401);
        $this->assertSame('REFRESH_TOKEN_REUSED', $this->decodeJsonResponse($reusedExpired)['code']);
        $this->assertNotNull((new RefreshTokenModel())->find($newLegitSession['id'])['revoked_at']);
    }

    public function testMeReturnsProfileAndRejectsImmediatelyAfterDeactivation(): void
    {
        $user  = $this->createUserFixture(['role' => 'customer']);
        $token = $this->issueJwtForUserRow($user);

        $ok = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $ok->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($ok->response()->getHeaderLine('Cache-Control')));
        $this->assertSame('no-cache', strtolower($ok->response()->getHeaderLine('Pragma')));

        $json = $this->decodeJsonResponse($ok);
        $this->assertSame((int) $user['id'], $json['data']['id']);
        $this->assertSame($user['email'], $json['data']['email']);
        $this->assertTrue($json['data']['is_active']);
        $this->assertArrayNotHasKey('password_hash', $json['data']);
        $this->assertArrayNotHasKey('token_version', $json['data']);
        $this->assertNotFalse(
            DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, (string) $json['data']['created_at']),
        );

        // Nonaktifkan akun di DB -> JWT lama wajib langsung ditolak 401 ACCOUNT_INACTIVE
        (new UserModel())->update((int) $user['id'], ['is_active' => 0]);

        $blocked = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $token,
        ]);
        $blocked->assertStatus(401);
        $this->assertSame('ACCOUNT_INACTIVE', $this->decodeJsonResponse($blocked)['code']);
    }

    public function testLogoutRevokesOwnRefreshTokenAndPreventsCrossUserIdor(): void
    {
        $userA  = $this->createUserFixture();
        $userB  = $this->createUserFixture();
        $tokenA = $this->createRefreshTokenFixture((int) $userA['id']);
        $tokenB = $this->createRefreshTokenFixture((int) $userB['id']);
        $jwtA   = $this->issueJwtForUserRow($userA);

        // Anti-IDOR: User A mengirim refresh_token milik User B -> 200 tetapi token User B TIDAK tercabut
        $idorAttempt = $this->postJson('/api/v1/auth/logout', [
            'refresh_token' => $tokenB['plain'],
        ], [
            'Authorization' => 'Bearer ' . $jwtA,
        ]);
        $idorAttempt->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($idorAttempt)['data']);
        $this->assertNull((new RefreshTokenModel())->find($tokenB['id'])['revoked_at'], 'Token milik user lain tidak boleh tercabut.');

        // Logout sah milik User A sendiri -> 200 & revoked_at terisi
        $ownLogout = $this->postJson('/api/v1/auth/logout', [
            'refresh_token' => $tokenA['plain'],
        ], [
            'Authorization' => 'Bearer ' . $jwtA,
        ]);
        $ownLogout->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($ownLogout)['data']);
        $this->assertNotNull((new RefreshTokenModel())->find($tokenA['id'])['revoked_at']);

        // Idempoten saat dipanggil ulang
        $repeatLogout = $this->postJson('/api/v1/auth/logout', [
            'refresh_token' => $tokenA['plain'],
        ], [
            'Authorization' => 'Bearer ' . $jwtA,
        ]);
        $repeatLogout->assertStatus(200);
    }

    public function testChangePasswordRejectsWrongCurrentPasswordWith422(): void
    {
        $user = $this->createUserFixture();
        $jwt  = $this->issueJwtForUserRow($user);

        $res = $this->putJson('/api/v1/auth/password', [
            'current_password' => 'SandiLamaSalah#1',
            'new_password'     => 'SandiBaruKuat#2026',
        ], [
            'Authorization' => 'Bearer ' . $jwt,
        ]);

        $res->assertStatus(422);
        $json = $this->decodeJsonResponse($res);
        $this->assertSame('VALIDATION_ERROR', $json['code']);
        $this->assertArrayHasKey('current_password', $json['errors']);
    }

    public function testChangePasswordRevokesAllOldSessionsInvalidatesOldJwtAndIssuesFreshTokens(): void
    {
        $user    = $this->createUserFixture(['token_version' => 1]);
        $oldJwt  = $this->issueJwtForUserRow($user);
        $deviceA = $this->createRefreshTokenFixture((int) $user['id']);
        $deviceB = $this->createRefreshTokenFixture((int) $user['id']);

        $res = $this->putJson('/api/v1/auth/password', [
            'current_password' => $user['plain_password'],
            'new_password'     => 'SandiBaruSuper#2026',
        ], [
            'Authorization' => 'Bearer ' . $oldJwt,
        ]);

        $res->assertStatus(200);
        $res->assertHeader('X-RateLimit-Limit', '10');
        $this->assertStringContainsString('no-store', strtolower($res->response()->getHeaderLine('Cache-Control')));

        $json = $this->decodeJsonResponse($res);
        $this->assertSame('success', $json['status']);
        $this->assertSame('Bearer', $json['data']['token_type']);
        $this->assertSame(900, $json['data']['expires_in']);
        $newJwt          = (string) $json['data']['access_token'];
        $newRefreshToken = (string) $json['data']['refresh_token'];
        $this->assertNotEmpty($newJwt);
        $this->assertNotEmpty($newRefreshToken);

        // Keputusan B2: token_version naik +1 & seluruh refresh_tokens lama tercabut
        $updatedUser = (new UserModel())->find((int) $user['id']);
        $this->assertSame(2, (int) $updatedUser['token_version']);
        $this->assertNotNull((new RefreshTokenModel())->find($deviceA['id'])['revoked_at']);
        $this->assertNotNull((new RefreshTokenModel())->find($deviceB['id'])['revoked_at']);

        // Access Token lama langsung mati seketika (B2), Access Token baru langsung valid (4A)
        $oldMe = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $oldJwt,
        ]);
        $oldMe->assertStatus(401);
        $this->assertSame('TOKEN_INVALID', $this->decodeJsonResponse($oldMe)['code']);

        $newMe = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $newJwt,
        ]);
        $newMe->assertStatus(200);

        // Refresh token baru langsung sah untuk rotasi berikutnya
        $freshRow = (new RefreshTokenModel())
            ->where('token_hash', hash('sha256', $newRefreshToken))
            ->first();
        $this->assertNotNull($freshRow);
        $this->assertNull($freshRow['revoked_at']);

        // Sandi baru langsung bisa login, sandi lama ditolak
        $oldPassLogin = $this->postJson('/api/v1/auth/login', [
            'email'    => $user['email'],
            'password' => $user['plain_password'],
        ]);
        $oldPassLogin->assertStatus(401);

        $newPassLogin = $this->postJson('/api/v1/auth/login', [
            'email'    => $user['email'],
            'password' => 'SandiBaruSuper#2026',
        ]);
        $newPassLogin->assertStatus(200);
    }
}
