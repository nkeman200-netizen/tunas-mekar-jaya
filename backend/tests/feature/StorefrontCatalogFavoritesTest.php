<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class StorefrontCatalogFavoritesTest extends CIUnitTestCase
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

    /**
     * @return array{
     *     catLeaf: int,
     *     catMedia: int,
     *     catInactive: int,
     *     prodMonstera: int,
     *     prodAglaonema: int,
     *     prodPupuk: int,
     *     prodInactive: int,
     *     prodArchived: int
     * }
     */
    private function seedStorefrontFixtures(): array
    {
        $now = date('Y-m-d H:i:s');

        $this->db->table('categories')->insert([
            'name' => 'Tanaman Hias Daun', 'slug' => 'tanaman-hias-daun', 'is_active' => 1, 'created_at' => $now, 'updated_at' => $now,
        ]);
        $catLeaf = (int) $this->db->insertID();

        $this->db->table('categories')->insert([
            'name' => 'Pupuk & Media Tanam', 'slug' => 'pupuk-media-tanam', 'is_active' => 1, 'created_at' => $now, 'updated_at' => $now,
        ]);
        $catMedia = (int) $this->db->insertID();

        $this->db->table('categories')->insert([
            'name' => 'Kategori Nonaktif', 'slug' => 'kategori-nonaktif', 'is_active' => 0, 'created_at' => $now, 'updated_at' => $now,
        ]);
        $catInactive = (int) $this->db->insertID();

        $insertProd = function (array $row) use ($now): int {
            $this->db->table('products')->insert(array_merge([
                'description'             => 'Deskripsi lengkap produk tanaman hias Tunas Mekar Jaya.',
                'stock'                   => 10,
                'weight_grams'            => 500,
                'pot_size'                => 'Pot 20 cm',
                'leaf_condition'          => 'Rimbun segar',
                'growing_medium'          => 'Sekam Bakar',
                'care_tips'               => 'Siram 2 hari sekali, cahaya teduh.',
                'butuh_kemasan_protektif' => 1,
                'is_active'               => 1,
                'created_at'              => $now,
                'updated_at'              => $now,
                'deleted_at'              => null,
            ], $row));

            return (int) $this->db->insertID();
        };

        $prodMonstera = $insertProd([
            'category_id' => $catLeaf, 'name' => 'Monstera Deliciosa', 'slug' => 'monstera-deliciosa', 'price' => 185000, 'growing_medium' => 'Sekam Bakar',
        ]);
        $prodAglaonema = $insertProd([
            'category_id' => $catLeaf, 'name' => 'Aglaonema Red', 'slug' => 'aglaonema-red', 'price' => 95000, 'growing_medium' => 'Cocopeat',
        ]);
        $prodPupuk = $insertProd([
            'category_id' => $catMedia, 'name' => 'Pupuk Organik NPK', 'slug' => 'pupuk-organik-npk', 'price' => 25000, 'growing_medium' => null, 'butuh_kemasan_protektif' => 0,
        ]);
        $prodInactive = $insertProd([
            'category_id' => $catLeaf, 'name' => 'Produk Nonaktif', 'slug' => 'produk-nonaktif', 'price' => 50000, 'is_active' => 0,
        ]);
        $prodArchived = $insertProd([
            'category_id' => $catLeaf, 'name' => 'Produk Arsip', 'slug' => 'produk-arsip', 'price' => 60000, 'deleted_at' => $now,
        ]);

        $this->db->table('product_images')->insert([
            'product_id' => $prodMonstera,
            'image_url'  => '/uploads/products/monstera-main.jpg',
            'is_primary' => 1,
            'sort_order' => 0,
            'created_at' => $now,
            'updated_at' => $now,
        ]);

        return [
            'catLeaf'       => $catLeaf,
            'catMedia'      => $catMedia,
            'catInactive'   => $catInactive,
            'prodMonstera'  => $prodMonstera,
            'prodAglaonema' => $prodAglaonema,
            'prodPupuk'     => $prodPupuk,
            'prodInactive'  => $prodInactive,
            'prodArchived'  => $prodArchived,
        ];
    }

    public function testPublicCategoriesHighlightsAndAntiLeakVisibility(): void
    {
        $fx = $this->seedStorefrontFixtures();

        // Guest dapat akses categories -> hanya kategori aktif (2), hitung produk aktif saja
        $catRes = $this->getJson('/api/v1/categories');
        $catRes->assertStatus(200);
        $cats = $this->decodeJsonResponse($catRes)['data'];
        $this->assertCount(2, $cats);
        $leafCat = array_values(array_filter($cats, static fn (array $c): bool => $c['id'] === $fx['catLeaf']))[0];
        $this->assertSame(2, $leafCat['product_count']);

        // Highlights untuk Beranda
        $hlRes = $this->getJson('/api/v1/products/highlights');
        $hlRes->assertStatus(200);
        $hl = $this->decodeJsonResponse($hlRes)['data'];
        $this->assertCount(2, $hl['categories']);
        $this->assertNotEmpty($hl['latest_products']);
        $this->assertNotEmpty($hl['complementary_products']);
        $this->assertContains('Sekam Bakar', $hl['growing_medium_options']);
        $this->assertContains('Cocopeat', $hl['growing_medium_options']);

        // Detail produk arsip/nonaktif -> 404
        $this->getJson('/api/v1/products/' . $fx['prodInactive'])->assertStatus(404);
        $this->getJson('/api/v1/products/' . $fx['prodArchived'])->assertStatus(404);
        $this->getJson('/api/v1/products/produk-arsip')->assertStatus(404);
    }

    public function testPublicProductsSearchFilterSortAndDetailBySlug(): void
    {
        $fx = $this->seedStorefrontFixtures();

        // List all aktif -> hanya 3 produk (bukan 5)
        $allRes = $this->getJson('/api/v1/products?sort=price_asc');
        $allRes->assertStatus(200);
        $allBody = $this->decodeJsonResponse($allRes);
        $this->assertCount(3, $allBody['data']);
        $this->assertSame('Pupuk Organik NPK', $allBody['data'][0]['name']);
        $this->assertSame('Monstera Deliciosa', $allBody['data'][2]['name']);

        // Filter growing_medium & rentang harga
        $filtered = $this->getJson('/api/v1/products?growing_medium=Cocopeat&min_price=50000&max_price=120000');
        $filtered->assertStatus(200);
        $items = $this->decodeJsonResponse($filtered)['data'];
        $this->assertCount(1, $items);
        $this->assertSame($fx['prodAglaonema'], $items[0]['id']);

        // Validasi 422 min_price > max_price & invalid sort
        $this->getJson('/api/v1/products?min_price=200000&max_price=100000')->assertStatus(422);
        $this->getJson('/api/v1/products?sort=invalid_sort')->assertStatus(422);

        // Detail by slug -> 200 dengan primary image & related_products
        $detail = $this->getJson('/api/v1/products/monstera-deliciosa');
        $detail->assertStatus(200);
        $data = $this->decodeJsonResponse($detail)['data'];
        $this->assertSame($fx['prodMonstera'], $data['id']);
        $this->assertFalse($data['is_favorited']);
        $this->assertCount(1, $data['images']);
        $this->assertNotEmpty($data['related_products']);
    }

    public function testFavoritesRbacIdempotencyAndDetailIsFavorited(): void
    {
        $fx       = $this->seedStorefrontFixtures();
        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'fav.cust@example.com']);
        $staff    = $this->createUserFixture(['role' => 'staff', 'email' => 'fav.staff@example.com']);

        $custHeaders  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $staffHeaders = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];

        // Guest -> 401, Staff -> 403
        $this->getJson('/api/v1/favorites')->assertStatus(401);
        $this->postJson('/api/v1/favorites/' . $fx['prodMonstera'], [])->assertStatus(401);
        $this->getJson('/api/v1/favorites', $staffHeaders)->assertStatus(403);
        $this->postJson('/api/v1/favorites/' . $fx['prodMonstera'], [], $staffHeaders)->assertStatus(403);

        // Produk arsip tidak bisa difavoritkan -> 404
        $this->postJson('/api/v1/favorites/' . $fx['prodArchived'], [], $custHeaders)->assertStatus(404);

        // Tambah favorit idempoten (201 lalu 200)
        $add1 = $this->postJson('/api/v1/favorites/' . $fx['prodMonstera'], [], $custHeaders);
        $add1->assertStatus(201);
        $add2 = $this->postJson('/api/v1/favorites/' . $fx['prodMonstera'], [], $custHeaders);
        $add2->assertStatus(200);

        // GET /favorites mengembalikan Monstera
        $list = $this->getJson('/api/v1/favorites', $custHeaders);
        $list->assertStatus(200);
        $listBody = $this->decodeJsonResponse($list);
        $this->assertCount(1, $listBody['data']);
        $this->assertSame($fx['prodMonstera'], $listBody['data'][0]['id']);

        // Detail produk dengan token Customer -> is_favorited = true
        $detailAuth = $this->getJson('/api/v1/products/' . $fx['prodMonstera'], $custHeaders);
        $detailAuth->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($detailAuth)['data']['is_favorited']);

        // DELETE idempoten (200)
        $del1 = $this->withHeaders(array_merge(['Accept' => 'application/json'], $custHeaders))
            ->call('DELETE', '/api/v1/favorites/' . $fx['prodMonstera']);
        $del1->assertStatus(200);

        $listAfter = $this->getJson('/api/v1/favorites', $custHeaders);
        $this->assertCount(0, $this->decodeJsonResponse($listAfter)['data']);
    }
}
