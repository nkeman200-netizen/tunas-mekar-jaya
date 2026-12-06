<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class ProfileEndpointTest extends CIUnitTestCase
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

    public function testGetProfileRequiresAuthAndAllowsAllActiveRolesWithNoStoreHeaders(): void
    {
        $guest = $this->getJson('/api/v1/profile');
        $guest->assertStatus(401);
        $this->assertSame('UNAUTHORIZED', $this->decodeJsonResponse($guest)['code']);

        foreach (['customer', 'staff', 'owner'] as $role) {
            $user   = $this->createUserFixture(['role' => $role]);
            $result = $this->getJson('/api/v1/profile', [
                'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($user),
            ]);

            $result->assertStatus(200);
            $this->assertStringContainsString('no-store', strtolower($result->response()->getHeaderLine('Cache-Control')));
            $this->assertSame('no-cache', strtolower($result->response()->getHeaderLine('Pragma')));

            $json = $this->decodeJsonResponse($result);
            $this->assertSame('/api/v1/profile', $json['links']['self']);
            $this->assertSame($role, $json['data']['role']);
            $this->assertSame($user['email'], $json['data']['email']);
            $this->assertArrayNotHasKey('password_hash', $json['data']);
            $this->assertArrayNotHasKey('token_version', $json['data']);
        }
    }

    public function testPutProfileUpdatesNameAndPhoneSafelyAndIgnoresImmutableFields(): void
    {
        $customer = $this->createUserFixture([
            'name'  => 'Nama Lama',
            'email' => 'asli@example.com',
            'phone' => '628123456789',
            'role'  => 'customer',
        ]);
        $jwt = $this->issueJwtForUserRow($customer);

        // 1. Key phone absen -> nomor lama dipertahankan; spoofing email/role/is_active/token_version diabaikan
        $keepPhone = $this->putJson('/api/v1/profile', [
            'name'          => '  Nama Baru  ',
            'email'         => 'hacker@example.com',
            'role'          => 'owner',
            'is_active'     => 0,
            'token_version' => 999,
        ], ['Authorization' => 'Bearer ' . $jwt]);

        $keepPhone->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($keepPhone->response()->getHeaderLine('Cache-Control')));
        $keepJson = $this->decodeJsonResponse($keepPhone);
        $this->assertSame('Nama Baru', $keepJson['data']['name']);
        $this->assertSame('628123456789', $keepJson['data']['phone']);
        $this->assertSame('asli@example.com', $keepJson['data']['email']);
        $this->assertSame('customer', $keepJson['data']['role']);

        // 2. phone = "" -> dikosongkan menjadi null
        $clearPhone = $this->putJson('/api/v1/profile', [
            'name'  => 'Nama Kedua',
            'phone' => '   ',
        ], ['Authorization' => 'Bearer ' . $jwt]);

        $clearPhone->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($clearPhone)['data']['phone']);

        // 2b. phone = literal null -> tetap valid & null
        $nullPhone = $this->putJson('/api/v1/profile', [
            'name'  => 'Nama Null Phone',
            'phone' => null,
        ], ['Authorization' => 'Bearer ' . $jwt]);

        $nullPhone->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($nullPhone)['data']['phone']);

        // 3. phone valid baru
        $setPhone = $this->putJson('/api/v1/profile', [
            'name'  => 'Nama Ketiga',
            'phone' => '+62 813-9999-0000',
        ], ['Authorization' => 'Bearer ' . $jwt]);

        $setPhone->assertStatus(200);
        $this->assertSame('+62 813-9999-0000', $this->decodeJsonResponse($setPhone)['data']['phone']);

        $freshRow = (new UserModel())->find((int) $customer['id']);
        $this->assertNotNull($freshRow);
        $this->assertSame('asli@example.com', $freshRow['email']);
        $this->assertSame('customer', $freshRow['role']);
        $this->assertSame(1, (int) $freshRow['token_version']);
    }

    public function testPutProfileRejectsInvalidInputsAndEmptyJsonArray(): void
    {
        $staff = $this->createUserFixture(['role' => 'staff']);
        $jwt   = $this->issueJwtForUserRow($staff);

        // JSON list kosong [] wajib 400 BAD_REQUEST
        $listBody = $this->withHeaders([
            'Accept'        => 'application/json',
            'Content-Type'  => 'application/json',
            'Authorization' => 'Bearer ' . $jwt,
        ])->withBody('[]')->call('PUT', '/api/v1/profile');
        $listBody->assertStatus(400);
        $this->assertSame('BAD_REQUEST', $this->decodeJsonResponse($listBody)['code']);

        // Guard permit_empty & digit wajib pada phone (W1 & C3)
        foreach ([
            ['name' => 'A', 'phone' => '62812345678'],
            ['name' => "Nama\nCRLF", 'phone' => '62812345678'],
            ['name' => 'Nama Valid', 'phone' => []],
            ['name' => 'Nama Valid', 'phone' => false],
            ['name' => 'Nama Valid', 'phone' => '--------'],
            ['name' => 'Nama Valid', 'phone' => '123'],
        ] as $invalidPayload) {
            $res = $this->putJson('/api/v1/profile', $invalidPayload, [
                'Authorization' => 'Bearer ' . $jwt,
            ]);
            $res->assertStatus(422);
            $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($res)['code']);
        }
    }
}
