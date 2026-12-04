<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use Firebase\JWT\JWT;
use Tests\Support\AuthTestFixtureTrait;

final class RbacFilterTest extends CIUnitTestCase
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
        // Wajib mereset routes & router setelah pemakaian $this->withRoutes(...) agar tidak merusak suite lain
        Services::resetSingle('routes');
        Services::resetSingle('router');
        $this->routes = null;
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testAuthFilterRejectsMissingMalformedExpiredStaleTokenVersionAndInactiveUser(): void
    {
        $user = $this->createUserFixture(['role' => 'customer', 'token_version' => 1]);

        $missing = $this->getJson('/api/v1/auth/me');
        $missing->assertStatus(401);
        $this->assertSame('UNAUTHORIZED', $this->decodeJsonResponse($missing)['code']);

        $nonBearer = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Basic dXNlcjpwYXNz',
        ]);
        $nonBearer->assertStatus(401);
        $this->assertSame('UNAUTHORIZED', $this->decodeJsonResponse($nonBearer)['code']);

        $invalidJwt = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer token.rusak.sekali',
        ]);
        $invalidJwt->assertStatus(401);
        $this->assertSame('TOKEN_INVALID', $this->decodeJsonResponse($invalidJwt)['code']);

        $now        = time();
        $expiredJwt = JWT::encode([
            'iss'  => 'tunas-mekar-jaya-api',
            'iat'  => $now - 600,
            'exp'  => $now - 30,
            'sub'  => (string) $user['id'],
            'role' => 'customer',
            'tv'   => 1,
        ], (string) getenv('JWT_SECRET'), 'HS256');

        $expiredRes = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $expiredJwt,
        ]);
        $expiredRes->assertStatus(401);
        $this->assertSame('TOKEN_EXPIRED', $this->decodeJsonResponse($expiredRes)['code']);

        // Keputusan B2: token_version usang langsung ditolak 401 TOKEN_INVALID
        $staleToken = $this->issueJwtForUserRow($user);
        (new UserModel())->update((int) $user['id'], ['token_version' => 2]);

        $staleRes = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $staleToken,
        ]);
        $staleRes->assertStatus(401);
        $this->assertSame('TOKEN_INVALID', $this->decodeJsonResponse($staleRes)['code']);

        // User nonaktif ditolak 401 ACCOUNT_INACTIVE
        $freshRow    = (new UserModel())->find((int) $user['id']);
        $activeToken = $this->issueJwtForUserRow($freshRow);
        (new UserModel())->update((int) $user['id'], ['is_active' => 0]);

        $inactiveRes = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $activeToken,
        ]);
        $inactiveRes->assertStatus(401);
        $this->assertSame('ACCOUNT_INACTIVE', $this->decodeJsonResponse($inactiveRes)['code']);
    }

    public function testRoleFilterEnforcesOwnerOnlyRoute(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $staff    = $this->createUserFixture(['role' => 'staff']);
        $owner    = $this->createUserFixture(['role' => 'owner']);

        $this->withRoutes([
            [
                'GET',
                'api/v1/_test/owner-only',
                static fn () => Services::response(null, false)
                    ->setStatusCode(200)
                    ->setJSON(['status' => 'success', 'data' => ['area' => 'owner']]),
                ['filter' => ['auth', 'role:owner']],
            ],
        ]);
        Services::resetSingle('router');

        $guestRes = $this->getJson('/api/v1/_test/owner-only');
        $guestRes->assertStatus(401);
        $this->assertSame('UNAUTHORIZED', $this->decodeJsonResponse($guestRes)['code']);

        $customerRes = $this->getJson('/api/v1/_test/owner-only', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer),
        ]);
        $customerRes->assertStatus(403);
        $this->assertSame('FORBIDDEN', $this->decodeJsonResponse($customerRes)['code']);

        $staffRes = $this->getJson('/api/v1/_test/owner-only', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff),
        ]);
        $staffRes->assertStatus(403);
        $this->assertSame('FORBIDDEN', $this->decodeJsonResponse($staffRes)['code']);

        $ownerRes = $this->getJson('/api/v1/_test/owner-only', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner),
        ]);
        $ownerRes->assertStatus(200);
        $this->assertSame('owner', $this->decodeJsonResponse($ownerRes)['data']['area']);
    }

    public function testRoleFilterEnforcesStaffAndOwnerRoute(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $staff    = $this->createUserFixture(['role' => 'staff']);
        $owner    = $this->createUserFixture(['role' => 'owner']);

        $this->withRoutes([
            [
                'GET',
                'api/v1/_test/staff-area',
                static fn () => Services::response(null, false)
                    ->setStatusCode(200)
                    ->setJSON(['status' => 'success', 'data' => ['area' => 'staff_or_owner']]),
                ['filter' => ['auth', 'role:staff,owner']],
            ],
        ]);
        Services::resetSingle('router');

        $customerRes = $this->getJson('/api/v1/_test/staff-area', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer),
        ]);
        $customerRes->assertStatus(403);
        $this->assertSame('FORBIDDEN', $this->decodeJsonResponse($customerRes)['code']);

        $staffRes = $this->getJson('/api/v1/_test/staff-area', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff),
        ]);
        $staffRes->assertStatus(200);

        $ownerRes = $this->getJson('/api/v1/_test/staff-area', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner),
        ]);
        $ownerRes->assertStatus(200);
    }

    public function testAuthContextDoesNotLeakAcrossSequentialRequestsInSameTest(): void
    {
        $owner    = $this->createUserFixture(['role' => 'owner']);
        $ownerJwt = $this->issueJwtForUserRow($owner);

        // Request 1: Owner terautentikasi -> 200
        $first = $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer ' . $ownerJwt,
        ]);
        $first->assertStatus(200);
        $this->assertSame('owner', $this->decodeJsonResponse($first)['data']['role']);

        // Request 2 dalam method test yang sama sebagai Guest (tanpa Authorization): wajib 401 (Keputusan 1A)
        $second = $this->getJson('/api/v1/auth/me');
        $second->assertStatus(401);
        $this->assertSame('UNAUTHORIZED', $this->decodeJsonResponse($second)['code']);
    }
}
