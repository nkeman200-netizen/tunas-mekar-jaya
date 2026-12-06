<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Database\Seeds\StoreSettingSeeder;
use App\Models\StoreSettingModel;
use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class AdminOpsSettingsStaffTest extends CIUnitTestCase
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
        $this->seed(StoreSettingSeeder::class);
    }

    protected function tearDown(): void
    {
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testRbacMatrixEnforcesGuestCustomerStaffAndOwnerBoundaries(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'cust.e2s2@example.com']);
        $staff    = $this->createUserFixture(['role' => 'staff', 'email' => 'staff.e2s2@example.com']);
        $owner    = $this->createUserFixture(['role' => 'owner', 'email' => 'owner.e2s2@example.com']);

        $customerHeaders = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $staffHeaders    = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $ownerHeaders    = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // Guest -> 401
        $this->getJson('/api/v1/admin/dashboard')->assertStatus(401);
        $this->getJson('/api/v1/admin/store-settings')->assertStatus(401);
        $this->getJson('/api/v1/admin/staff')->assertStatus(401);

        // Customer -> 403
        $this->getJson('/api/v1/admin/dashboard', $customerHeaders)->assertStatus(403);
        $this->getJson('/api/v1/admin/store-settings', $customerHeaders)->assertStatus(403);
        $this->getJson('/api/v1/admin/staff', $customerHeaders)->assertStatus(403);

        // Staff -> 200 dashboard, 403 owner-only endpoints
        $staffDash = $this->getJson('/api/v1/admin/dashboard', $staffHeaders);
        $staffDash->assertStatus(200);
        $this->assertStringContainsString('no-store', (string) $staffDash->response()->getHeaderLine('Cache-Control'));

        $this->getJson('/api/v1/admin/store-settings', $staffHeaders)->assertStatus(403);
        $this->putJson('/api/v1/admin/store-settings', ['store_name' => 'Hack'], $staffHeaders)->assertStatus(403);
        $this->getJson('/api/v1/admin/staff', $staffHeaders)->assertStatus(403);
        $this->postJson('/api/v1/admin/staff', ['name' => 'Hack'], $staffHeaders)->assertStatus(403);

        // Owner -> 200 semua GET
        $this->getJson('/api/v1/admin/dashboard', $ownerHeaders)->assertStatus(200);
        $this->getJson('/api/v1/admin/store-settings', $ownerHeaders)->assertStatus(200);
        $this->getJson('/api/v1/admin/staff', $ownerHeaders)->assertStatus(200);
    }

    public function testDashboardAggregatesCatalogLowStockAndForwardCompatibleOrders(): void
    {
        $staff = $this->createUserFixture(['role' => 'staff', 'email' => 'dash.staff@example.com', 'is_active' => 1]);
        $this->createUserFixture(['role' => 'staff', 'email' => 'dash.inactive@example.com', 'is_active' => 0]);

        $now = date('Y-m-d H:i:s');
        $this->db->table('categories')->insert([
            'name'        => 'Tanaman Hias Daun',
            'slug'        => 'tanaman-hias-daun',
            'description' => 'Kategori uji dashboard.',
            'is_active'   => 1,
            'created_at'  => $now,
            'updated_at'  => $now,
        ]);
        $catId = (int) $this->db->insertID();

        $products = [
            ['name' => 'Stok Habis A', 'slug' => 'stok-habis-a', 'stock' => 0, 'is_active' => 1, 'deleted_at' => null],
            ['name' => 'Stok Tipis B', 'slug' => 'stok-tipis-b', 'stock' => 2, 'is_active' => 1, 'deleted_at' => null],
            ['name' => 'Stok Tipis C', 'slug' => 'stok-tipis-c', 'stock' => 5, 'is_active' => 1, 'deleted_at' => null],
            ['name' => 'Stok Aman D', 'slug' => 'stok-aman-d', 'stock' => 25, 'is_active' => 1, 'deleted_at' => null],
            ['name' => 'Nonaktif Tipis E', 'slug' => 'nonaktif-tipis-e', 'stock' => 1, 'is_active' => 0, 'deleted_at' => null],
            ['name' => 'Arsip Tipis F', 'slug' => 'arsip-tipis-f', 'stock' => 1, 'is_active' => 0, 'deleted_at' => $now],
        ];
        foreach ($products as $p) {
            $this->db->table('products')->insert([
                'category_id'             => $catId,
                'name'                    => $p['name'],
                'slug'                    => $p['slug'],
                'description'             => 'Deskripsi produk uji dashboard.',
                'price'                   => 45000,
                'stock'                   => $p['stock'],
                'weight_grams'            => 500,
                'butuh_kemasan_protektif' => 1,
                'is_active'               => $p['is_active'],
                'created_at'              => $now,
                'updated_at'              => $now,
                'deleted_at'              => $p['deleted_at'],
            ]);
        }

        $headers = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $res     = $this->getJson('/api/v1/admin/dashboard', $headers);
        $res->assertStatus(200);

        $body = $this->decodeJsonResponse($res);
        $data = $body['data'];

        $this->assertSame(4, $data['active_products_count']);
        $this->assertSame(3, $data['low_stock_products_count']);
        $this->assertSame(1, $data['archived_products_count']);
        $this->assertSame(1, $data['active_staff_count']);
        $this->assertFalse($data['orders_module_ready']);
        $this->assertSame(0, $data['today_orders_count']);
        $this->assertSame(0, $data['pending_process_orders_count']);
        $this->assertSame(0, $data['pending_cancellation_requests_count']);

        $this->assertCount(3, $data['low_stock_products']);
        $this->assertSame('Stok Habis A', $data['low_stock_products'][0]['name']);
        $this->assertSame(0, $data['low_stock_products'][0]['stock']);
        $this->assertSame('Stok Tipis B', $data['low_stock_products'][1]['name']);
        $this->assertSame('Stok Tipis C', $data['low_stock_products'][2]['name']);
    }

    public function testOwnerStoreSettingsValidationNormalizationAndAtomicUpsert(): void
    {
        $owner   = $this->createUserFixture(['role' => 'owner', 'email' => 'owner.set@example.com']);
        $headers = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // GET default seeded
        $getRes = $this->getJson('/api/v1/admin/store-settings', $headers);
        $getRes->assertStatus(200);
        $this->assertSame(10000, $this->decodeJsonResponse($getRes)['data']['protective_packaging_fee']);

        // Partial origin_*_id -> 422
        $partialOrigin = $this->putJson('/api/v1/admin/store-settings', [
            'store_name'               => 'Tunas Mekar Jaya',
            'origin_province_id'       => 10,
            'origin_city_id'           => 105,
            'origin_subdistrict_id'    => null,
            'origin_label'             => 'Cilacap',
            'protective_packaging_fee' => 15000,
            'whatsapp_number'          => '081234567890',
            'store_address'            => 'Jl. Gatot Subroto No. 10, Cilacap',
        ], $headers);
        $partialOrigin->assertStatus(422);
        $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($partialOrigin)['code']);

        // Negative fee & invalid WA -> 422
        $invalidFee = $this->putJson('/api/v1/admin/store-settings', [
            'store_name'               => 'Tunas Mekar Jaya',
            'origin_province_id'       => null,
            'origin_city_id'           => null,
            'origin_subdistrict_id'    => null,
            'origin_label'             => null,
            'protective_packaging_fee' => -500,
            'whatsapp_number'          => '----',
            'store_address'            => 'Jl. Gatot Subroto No. 10, Cilacap',
        ], $headers);
        $invalidFee->assertStatus(422);

        // Update valid + normalisasi WA 08... -> 628...
        $validRes = $this->putJson('/api/v1/admin/store-settings', [
            'store_name'               => 'Tunas Mekar Jaya Cilacap',
            'origin_province_id'       => 10,
            'origin_city_id'           => 105,
            'origin_subdistrict_id'    => 1450,
            'origin_label'             => 'Cilacap Tengah, Kab. Cilacap, Jawa Tengah',
            'protective_packaging_fee' => 12500,
            'whatsapp_number'          => '+62 812-3456-7890',
            'store_address'            => 'Jl. Gatot Subroto No. 10, Cilacap Tengah',
        ], $headers);
        $validRes->assertStatus(200);
        $updated = $this->decodeJsonResponse($validRes)['data'];
        $this->assertSame('Tunas Mekar Jaya Cilacap', $updated['store_name']);
        $this->assertSame(1450, $updated['origin_subdistrict_id']);
        $this->assertSame(12500, $updated['protective_packaging_fee']);
        $this->assertSame('6281234567890', $updated['whatsapp_number']);

        // Atomic upsert saat tabel kosong
        (new StoreSettingModel($this->db))->where('id', 1)->delete();
        $this->getJson('/api/v1/admin/store-settings', $headers)->assertStatus(404);

        $upsertRes = $this->putJson('/api/v1/admin/store-settings', [
            'store_name'               => 'Tunas Mekar Rebuilt',
            'origin_province_id'       => null,
            'origin_city_id'           => null,
            'origin_subdistrict_id'    => null,
            'origin_label'             => null,
            'protective_packaging_fee' => 8000,
            'whatsapp_number'          => '081398765432',
            'store_address'            => 'Jl. Dr. Soetomo No. 5, Cilacap',
        ], $headers);
        $upsertRes->assertStatus(200);
        $this->assertSame('6281398765432', $this->decodeJsonResponse($upsertRes)['data']['whatsapp_number']);
    }

    public function testOwnerStaffCrudIsolationAndInstantSessionRevocation(): void
    {
        $owner    = $this->createUserFixture(['role' => 'owner', 'email' => 'owner.hr@example.com', 'name' => 'Pemilik Toko']);
        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'budi.cust@example.com', 'name' => 'Budi Pembeli']);
        $headers  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // Create staff (role dipaksa staff meski payload kirim owner)
        $createRes = $this->postJson('/api/v1/admin/staff', [
            'name'     => 'Budi Karyawan',
            'email'    => 'BUDI.STAFF@example.com',
            'phone'    => '081299998888',
            'password' => 'Rahasia123!',
            'role'     => 'owner',
        ], $headers);
        $createRes->assertStatus(201);
        $staffData = $this->decodeJsonResponse($createRes)['data'];
        $staffId   = (int) $staffData['id'];
        $this->assertSame('staff', $staffData['role']);
        $this->assertSame('budi.staff@example.com', $staffData['email']);
        $this->assertTrue($staffData['is_active']);
        $this->assertArrayNotHasKey('password_hash', $staffData);

        // Duplicate email -> 409 EMAIL_TAKEN
        $dupRes = $this->postJson('/api/v1/admin/staff', [
            'name'     => 'Duplikat',
            'email'    => 'budi.staff@example.com',
            'password' => 'Rahasia123!',
        ], $headers);
        $dupRes->assertStatus(409);
        $this->assertSame('EMAIL_TAKEN', $this->decodeJsonResponse($dupRes)['code']);

        // Search "Budi" tidak boleh membocorkan Budi Pembeli (customer)
        $listRes = $this->getJson('/api/v1/admin/staff?search=Budi', $headers);
        $listRes->assertStatus(200);
        $listBody = $this->decodeJsonResponse($listRes);
        $this->assertCount(1, $listBody['data']);
        $this->assertSame($staffId, $listBody['data'][0]['id']);
        $this->assertSame(1, $listBody['meta']['total']);

        // Target isolation: PUT/PATCH ke owner atau customer -> 404
        $this->patchJson('/api/v1/admin/staff/' . $owner['id'] . '/status', ['is_active' => false], $headers)->assertStatus(404);
        $this->patchJson('/api/v1/admin/staff/' . $customer['id'] . '/status', ['is_active' => false], $headers)->assertStatus(404);

        // Strict boolean guard: string "false" ditolak 422
        $badBool = $this->patchJson('/api/v1/admin/staff/' . $staffId . '/status', ['is_active' => 'false'], $headers);
        $badBool->assertStatus(422);

        // Staff login -> dapatkan access_token & refresh_token
        $loginRes = $this->postJson('/api/v1/auth/login', [
            'email'    => 'budi.staff@example.com',
            'password' => 'Rahasia123!',
        ]);
        $loginRes->assertStatus(200);
        $tokens = $this->decodeJsonResponse($loginRes)['data'];
        $staffAuthHeader = ['Authorization' => 'Bearer ' . $tokens['access_token']];

        // Sebelum dinonaktifkan, /auth/me berhasil 200
        $this->getJson('/api/v1/auth/me', $staffAuthHeader)->assertStatus(200);

        // Owner nonaktifkan staff -> token_version naik & refresh_tokens revoked
        $deactivateRes = $this->patchJson('/api/v1/admin/staff/' . $staffId . '/status', ['is_active' => false], $headers);
        $deactivateRes->assertStatus(200);
        $this->assertFalse($this->decodeJsonResponse($deactivateRes)['data']['is_active']);

        // Instant session revocation: access token lama & refresh token lama langsung 401
        $this->getJson('/api/v1/auth/me', $staffAuthHeader)->assertStatus(401);
        $this->postJson('/api/v1/auth/refresh', ['refresh_token' => $tokens['refresh_token']])->assertStatus(401);

        // Owner update nama + aktifkan kembali + ganti password
        $updateRes = $this->putJson('/api/v1/admin/staff/' . $staffId, [
            'name'      => 'Budi Senior',
            'phone'     => '081377776666',
            'is_active' => true,
            'password'  => 'PasswordBaru99!',
        ], $headers);
        $updateRes->assertStatus(200);
        $updatedStaff = $this->decodeJsonResponse($updateRes)['data'];
        $this->assertSame('Budi Senior', $updatedStaff['name']);
        $this->assertTrue($updatedStaff['is_active']);

        // Staff bisa login dengan password baru
        $relogin = $this->postJson('/api/v1/auth/login', [
            'email'    => 'budi.staff@example.com',
            'password' => 'PasswordBaru99!',
        ]);
        $relogin->assertStatus(200);

        // Pastikan token_version bertambah di DB
        $row = (new UserModel($this->db))->find($staffId);
        $this->assertGreaterThanOrEqual(3, (int) $row['token_version']);
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    private function patchJson(string $path, array $payload, array $headers = []): \CodeIgniter\Test\TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->call('PATCH', $path);
    }
}
