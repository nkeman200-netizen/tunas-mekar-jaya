<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\CategoryModel;
use App\Models\ProductModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class AdminProductApiTest extends CIUnitTestCase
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

    private function createCategoryFixture(string $name = 'Tanaman Hias'): int
    {
        return (int) (new CategoryModel())->insert([
            'name'      => $name,
            'slug'      => strtolower(str_replace(' ', '-', $name)) . '-' . bin2hex(random_bytes(3)),
            'is_active' => 1,
        ]);
    }

    public function testProductCrudBiologicalSpecsStockUpdateSoftDeleteAndRestore(): void
    {
        $staff   = $this->createUserFixture(['role' => 'staff']);
        $headers = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $catId   = $this->createCategoryFixture('Tanaman Indoor');

        // 1. Create produk lengkap dengan spesifikasi biologis & butuh_kemasan_protektif
        $createRes = $this->postJson('/api/v1/admin/products', [
            'category_id'             => $catId,
            'name'                    => 'Monstera Deliciosa 100%',
            'description'             => 'Tanaman hias daun berlubang sehat rimbun.',
            'price'                   => 145000,
            'stock'                   => 4,
            'weight_grams'            => 1500,
            'pot_size'                => 'Pot 20 cm',
            'leaf_condition'          => '5-6 daun segar bebas bercak',
            'growing_medium'          => 'Sekam bakar, cocopeat, perlite',
            'care_tips'               => 'Siram 2 hari sekali, cahaya tidak langsung.',
            'butuh_kemasan_protektif' => true,
            'is_active'               => true,
        ], $headers);
        $createRes->assertStatus(201);
        $product = $this->decodeJsonResponse($createRes)['data'];
        $this->assertSame('monstera-deliciosa-100', $product['slug']);
        $this->assertSame(145000, $product['price']);
        $this->assertSame(4, $product['stock']);
        $this->assertTrue($product['butuh_kemasan_protektif']);
        $this->assertFalse($product['is_archived']);
        $this->assertSame($catId, $product['category']['id']);

        // 2. Patch stok cepat
        $stockRes = $this->withHeaders(array_merge($headers, ['Content-Type' => 'application/json', 'Accept' => 'application/json']))
            ->withBody(json_encode(['stock' => 12], JSON_THROW_ON_ERROR))
            ->call('PATCH', '/api/v1/admin/products/' . $product['id'] . '/stock');
        $stockRes->assertStatus(200);
        $this->assertSame(12, $this->decodeJsonResponse($stockRes)['data']['stock']);

        // 3. Update produk (slug tetap immutable)
        $updateRes = $this->putJson('/api/v1/admin/products/' . $product['id'], [
            'category_id'             => $catId,
            'name'                    => 'Monstera Deliciosa King',
            'description'             => 'Tanaman hias daun dewasa sehat.',
            'price'                   => 175000,
            'stock'                   => 3,
            'weight_grams'            => 1800,
            'pot_size'                => 'Pot 25 cm',
            'leaf_condition'          => '7 daun segar',
            'growing_medium'          => 'Sekam bakar',
            'care_tips'               => null,
            'butuh_kemasan_protektif' => true,
            'is_active'               => true,
        ], $headers);
        $updateRes->assertStatus(200);
        $updated = $this->decodeJsonResponse($updateRes)['data'];
        $this->assertSame('monstera-deliciosa-100', $updated['slug']);
        $this->assertSame(175000, $updated['price']);
        $this->assertNull($updated['care_tips']);

        // 4. Filter list: low_stock=true, search aman dari wildcard %, pagination meta
        $listLowStock = $this->getJson('/api/v1/admin/products?low_stock=true&search=King&page=1&per_page=10', $headers);
        $listLowStock->assertStatus(200);
        $listPayload = $this->decodeJsonResponse($listLowStock);
        $this->assertCount(1, $listPayload['data']);
        $this->assertSame(1, $listPayload['meta']['total']);
        $this->assertSame(10, $listPayload['meta']['perPage']);

        // Wildcard '%' mentah tidak boleh mengembalikan semua produk jika tidak mengandung literal '%'
        $wildcardRes = $this->getJson('/api/v1/admin/products?search=%25', $headers);
        $wildcardRes->assertStatus(200);
        $this->assertCount(0, $this->decodeJsonResponse($wildcardRes)['data']);

        // 5. Restore sebelum diarsip -> 409 PRODUCT_NOT_ARCHIVED
        $prematureRestore = $this->postJson('/api/v1/admin/products/' . $product['id'] . '/restore', [], $headers);
        $prematureRestore->assertStatus(409);
        $this->assertSame('PRODUCT_NOT_ARCHIVED', $this->decodeJsonResponse($prematureRestore)['code']);

        // 6. Soft Delete / Arsipkan (RULE-12: baris DB tetap ada dengan deleted_at != null & is_active = 0)
        $delRes = $this->withHeaders($headers)->withBody('')->call('DELETE', '/api/v1/admin/products/' . $product['id']);
        $delRes->assertStatus(200);
        $archivedData = $this->decodeJsonResponse($delRes)['data'];
        $this->assertTrue($archivedData['is_archived']);
        $this->assertFalse($archivedData['is_active']);

        $rawRow = (new ProductModel())->withDeleted()->find($product['id']);
        $this->assertNotNull($rawRow);
        $this->assertNotNull($rawRow['deleted_at']);

        // 7. Produk arsip tetap bisa dilihat di GET detail & filter status=archived, tapi PUT/PATCH ditolak 409
        $detailArchived = $this->getJson('/api/v1/admin/products/' . $product['id'], $headers);
        $detailArchived->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($detailArchived)['data']['is_archived']);

        $listArchived = $this->getJson('/api/v1/admin/products?status=archived', $headers);
        $listArchived->assertStatus(200);
        $this->assertCount(1, $this->decodeJsonResponse($listArchived)['data']);

        $editArchived = $this->withHeaders(array_merge($headers, ['Content-Type' => 'application/json', 'Accept' => 'application/json']))
            ->withBody(json_encode(['stock' => 9], JSON_THROW_ON_ERROR))
            ->call('PATCH', '/api/v1/admin/products/' . $product['id'] . '/stock');
        $editArchived->assertStatus(409);
        $this->assertSame('PRODUCT_ARCHIVED', $this->decodeJsonResponse($editArchived)['code']);

        // 8. Restore produk -> aktif kembali (deleted_at === null, is_active === true)
        $restoreRes = $this->postJson('/api/v1/admin/products/' . $product['id'] . '/restore', [], $headers);
        $restoreRes->assertStatus(200);
        $restored = $this->decodeJsonResponse($restoreRes)['data'];
        $this->assertFalse($restored['is_archived']);
        $this->assertTrue($restored['is_active']);
        $this->assertNull($restored['deleted_at']);
    }

    public function testCreateRejectsInvalidTypesAndNonExistentCategory(): void
    {
        $owner   = $this->createUserFixture(['role' => 'owner']);
        $headers = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        $res = $this->postJson('/api/v1/admin/products', [
            'category_id'             => 999999,
            'name'                    => 'A',
            'description'             => 'Pendek',
            'price'                   => -500,
            'stock'                   => -1,
            'weight_grams'            => 0,
            'butuh_kemasan_protektif' => 'yes',
        ], $headers);
        $res->assertStatus(422);
        $json = $this->decodeJsonResponse($res);
        $this->assertSame('VALIDATION_ERROR', $json['code']);
        $this->assertArrayHasKey('butuh_kemasan_protektif', $json['errors']);
    }

    public function testRbacAndQueryValidationPreventPageOverflowAndInvalidFilters(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $staff    = $this->createUserFixture(['role' => 'staff']);
        $headers  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];

        // RBAC: Guest 401, Customer 403
        $this->getJson('/api/v1/admin/products')->assertStatus(401);
        $this->getJson('/api/v1/admin/products', [
            'Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer),
        ])->assertStatus(403);

        // Overflow page & query tidak valid wajib ditolak 422 (bukan TypeError 500)
        $overflow = $this->getJson('/api/v1/admin/products?page=9999999999999999999&per_page=20', $headers);
        $overflow->assertStatus(422);
        $this->assertArrayHasKey('page', $this->decodeJsonResponse($overflow)['errors']);

        $badFilters = $this->getJson('/api/v1/admin/products?per_page=999&status=invalid&low_stock=maybe', $headers);
        $badFilters->assertStatus(422);
        $errors = $this->decodeJsonResponse($badFilters)['errors'];
        $this->assertArrayHasKey('per_page', $errors);
        $this->assertArrayHasKey('status', $errors);
        $this->assertArrayHasKey('low_stock', $errors);
    }
}
