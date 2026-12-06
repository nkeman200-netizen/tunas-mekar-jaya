<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\CategoryModel;
use App\Models\ProductModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class AdminCategoryApiTest extends CIUnitTestCase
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

    public function testRbacEnforcesStaffAndOwnerOnly(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $staff    = $this->createUserFixture(['role' => 'staff']);
        $owner    = $this->createUserFixture(['role' => 'owner']);

        $this->getJson('/api/v1/admin/categories')->assertStatus(401);

        $customerRes = $this->getJson('/api/v1/admin/categories', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer),
        ]);
        $customerRes->assertStatus(403);

        $staffRes = $this->getJson('/api/v1/admin/categories', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff),
        ]);
        $staffRes->assertStatus(200);

        $ownerRes = $this->getJson('/api/v1/admin/categories', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner),
        ]);
        $ownerRes->assertStatus(200);
    }

    public function testCreateListUpdateWithImmutableSlugAndRejectDeleteWhenInUse(): void
    {
        $staff = $this->createUserFixture(['role' => 'staff']);
        $headers = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];

        // 1. Create pertama & duplikat nama menghasilkan slug unik -2
        $create1 = $this->postJson('/api/v1/admin/categories', [
            'name'        => 'Tanaman Hias Daun',
            'description' => 'Koleksi daun tropis',
            'is_active'   => true,
        ], $headers);
        $create1->assertStatus(201);
        $cat1 = $this->decodeJsonResponse($create1)['data'];
        $this->assertSame('tanaman-hias-daun', $cat1['slug']);
        $this->assertTrue($cat1['is_active']);

        $create2 = $this->postJson('/api/v1/admin/categories', [
            'name' => 'Tanaman Hias Daun',
        ], $headers);
        $create2->assertStatus(201);
        $cat2 = $this->decodeJsonResponse($create2)['data'];
        $this->assertSame('tanaman-hias-daun-2', $cat2['slug']);

        // 2. Update mempertahankan slug immutable
        $update = $this->putJson('/api/v1/admin/categories/' . $cat1['id'], [
            'name'        => 'Tanaman Hias Daun Premium',
            'description' => null,
            'is_active'   => true,
        ], $headers);
        $update->assertStatus(200);
        $updatedCat1 = $this->decodeJsonResponse($update)['data'];
        $this->assertSame('Tanaman Hias Daun Premium', $updatedCat1['name']);
        $this->assertSame('tanaman-hias-daun', $updatedCat1['slug']);
        $this->assertNull($updatedCat1['description']);

        // 3. Tambah produk di cat1 (1 aktif, 1 arsip) -> GET categories menampilkan agregasi akurat
        $productModel = new ProductModel();
        $productModel->insert([
            'category_id'             => $cat1['id'],
            'name'                    => 'Monstera',
            'slug'                    => 'monstera-test',
            'description'             => 'Monstera sehat',
            'price'                   => 145000,
            'stock'                   => 10,
            'weight_grams'            => 1200,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);
        $archivedId = (int) $productModel->insert([
            'category_id'             => $cat1['id'],
            'name'                    => 'Calathea Lama',
            'slug'                    => 'calathea-lama',
            'description'             => 'Produk arsip',
            'price'                   => 90000,
            'stock'                   => 0,
            'weight_grams'            => 800,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 0,
        ]);
        $productModel->delete($archivedId);

        $listRes = $this->getJson('/api/v1/admin/categories', $headers);
        $listRes->assertStatus(200);
        $items = $this->decodeJsonResponse($listRes)['data'];
        $foundCat1 = null;
        foreach ($items as $item) {
            if ($item['id'] === $cat1['id']) {
                $foundCat1 = $item;
            }
        }
        $this->assertNotNull($foundCat1);
        $this->assertSame(1, $foundCat1['product_count']);
        $this->assertSame(1, $foundCat1['archived_product_count']);

        // 4. Delete kategori yang masih dipakai -> 409 CATEGORY_IN_USE
        $delInUse = $this->withHeaders($headers)->withBody('')->call('DELETE', '/api/v1/admin/categories/' . $cat1['id']);
        $delInUse->assertStatus(409);
        $this->assertSame('CATEGORY_IN_USE', $this->decodeJsonResponse($delInUse)['code']);

        // 5. Delete kategori kosong -> 200 OK
        $delEmpty = $this->withHeaders($headers)->withBody('')->call('DELETE', '/api/v1/admin/categories/' . $cat2['id']);
        $delEmpty->assertStatus(200);
        $this->assertNull((new CategoryModel())->find($cat2['id']));

        // 6. Malformed JSON -> 400 BAD_REQUEST
        $badJson = $this->postRawJson('/api/v1/admin/categories', '[1,2,3]', $headers);
        $badJson->assertStatus(400);
        $this->assertSame('BAD_REQUEST', $this->decodeJsonResponse($badJson)['code']);
    }
}
