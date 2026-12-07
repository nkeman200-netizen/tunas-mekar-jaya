<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\CategoryModel;
use App\Models\ProductModel;
use App\Services\Catalog\LocalProductImageStorage;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Database;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;

final class ReviewsAndModerationApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private string $tempStorageDir;

    /** @var BaseConnection<object, object> */
    private BaseConnection $conn;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->conn           = Database::connect($this->DBGroup);
        $this->tempStorageDir = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'tmj_rev_api_' . bin2hex(random_bytes(6));
        mkdir($this->tempStorageDir, 0775, true);
        Services::injectMock('reviewImageStorage', new LocalProductImageStorage($this->tempStorageDir, '/uploads/reviews'));
        Services::resetSingle('reviewService');
        Services::resetSingle('storefrontCatalogService');
    }

    protected function tearDown(): void
    {
        $_FILES = [];
        $_POST  = [];
        Services::superglobals()->setFilesArray([]);
        Services::resetSingle('reviewImageStorage');
        Services::resetSingle('reviewService');
        Services::resetSingle('storefrontCatalogService');
        if (is_dir($this->tempStorageDir)) {
            $files = glob($this->tempStorageDir . DIRECTORY_SEPARATOR . '*');
            if (is_array($files)) {
                foreach ($files as $f) {
                    if (is_file($f)) {
                        @unlink($f);
                    }
                }
            }
            @rmdir($this->tempStorageDir);
        }
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    private function createTempPngPath(): string
    {
        $pngBytes = base64_decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            true,
        );
        $path = $this->tempStorageDir . DIRECTORY_SEPARATOR . 'upload_' . bin2hex(random_bytes(4)) . '.png';
        file_put_contents($path, (string) $pngBytes);

        return $path;
    }

    /**
     * @return array{
     *     customer: array<string, mixed>,
     *     otherCustomer: array<string, mixed>,
     *     staff: array<string, mixed>,
     *     owner: array<string, mixed>,
     *     categoryId: int,
     *     productId: int,
     *     productSlug: string,
     *     completedOrderId: int,
     *     completedItemId: int,
     *     shippedOrderId: int,
     *     shippedItemId: int
     * }
     */
    private function seedScenario(): array
    {
        $customer      = $this->createUserFixture(['role' => 'customer', 'name' => 'Rina Kartika']);
        $otherCustomer = $this->createUserFixture(['role' => 'customer', 'name' => 'Budi Santoso']);
        $staff         = $this->createUserFixture(['role' => 'staff', 'name' => 'Siti Staff']);
        $owner         = $this->createUserFixture(['role' => 'owner', 'name' => 'Pak Hendra']);

        $categoryId = (int) (new CategoryModel())->insert([
            'name'      => 'Tanaman Hias Daun',
            'slug'      => 'tanaman-daun-' . bin2hex(random_bytes(3)),
            'is_active' => 1,
        ]);
        $productSlug = 'calathea-orbifolia-' . bin2hex(random_bytes(3));
        $productId   = (int) (new ProductModel())->insert([
            'category_id'             => $categoryId,
            'name'                    => 'Calathea Orbifolia',
            'slug'                    => $productSlug,
            'description'             => 'Daun bergaris silver.',
            'price'                   => 95000,
            'stock'                   => 10,
            'weight_grams'            => 600,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);

        $now = '2026-12-07 03:00:00';
        $this->conn->table('orders')->insert([
            'order_code'               => 'TMJ-2026-C01',
            'user_id'                  => (int) $customer['id'],
            'fulfillment_method'       => 'pickup',
            'status'                   => 'completed',
            'payment_status'           => 'paid',
            'subtotal'                 => 95000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 0,
            'total_amount'             => 95000,
            'total_weight_grams'       => 600,
            'expires_at'               => '2026-12-07 04:00:00',
            'completed_at'             => $now,
            'created_at'               => $now,
            'updated_at'               => $now,
        ]);
        $completedOrderId = (int) $this->conn->insertID();

        $this->conn->table('order_items')->insert([
            'order_id'                => $completedOrderId,
            'product_id'              => $productId,
            'product_name'            => 'Calathea Orbifolia',
            'product_slug'            => $productSlug,
            'unit_price'              => 95000,
            'weight_grams'            => 600,
            'butuh_kemasan_protektif' => 1,
            'packaging_fee_per_unit'  => 0,
            'quantity'                => 1,
            'line_subtotal'           => 95000,
            'line_packaging_fee'      => 0,
            'created_at'              => $now,
        ]);
        $completedItemId = (int) $this->conn->insertID();

        $this->conn->table('orders')->insert([
            'order_code'               => 'TMJ-2026-S02',
            'user_id'                  => (int) $otherCustomer['id'],
            'fulfillment_method'       => 'pickup',
            'status'                   => 'shipped',
            'payment_status'           => 'paid',
            'subtotal'                 => 95000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 0,
            'total_amount'             => 95000,
            'total_weight_grams'       => 600,
            'expires_at'               => '2026-12-07 04:00:00',
            'created_at'               => $now,
            'updated_at'               => $now,
        ]);
        $shippedOrderId = (int) $this->conn->insertID();

        $this->conn->table('order_items')->insert([
            'order_id'                => $shippedOrderId,
            'product_id'              => $productId,
            'product_name'            => 'Calathea Orbifolia',
            'product_slug'            => $productSlug,
            'unit_price'              => 95000,
            'weight_grams'            => 600,
            'butuh_kemasan_protektif' => 1,
            'packaging_fee_per_unit'  => 0,
            'quantity'                => 1,
            'line_subtotal'           => 95000,
            'line_packaging_fee'      => 0,
            'created_at'              => $now,
        ]);
        $shippedItemId = (int) $this->conn->insertID();

        return [
            'customer'         => $customer,
            'otherCustomer'    => $otherCustomer,
            'staff'            => $staff,
            'owner'            => $owner,
            'categoryId'       => $categoryId,
            'productId'        => $productId,
            'productSlug'      => $productSlug,
            'completedOrderId' => $completedOrderId,
            'completedItemId'  => $completedItemId,
            'shippedOrderId'   => $shippedOrderId,
            'shippedItemId'    => $shippedItemId,
        ];
    }

    public function testEndToEndReviewMultipartUploadPublicMaskingOrderDtoEnrichmentAndOwnerModerationRbac(): void
    {
        $fx = $this->seedScenario();

        $custHeaders  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($fx['customer'])];
        $otherHeaders = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($fx['otherCustomer'])];
        $staffHeaders = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($fx['staff'])];
        $ownerHeaders = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($fx['owner'])];

        // 1. Guest & Role isolation sebelum mengirim ulasan
        $this->postJson(
            "/api/v1/orders/{$fx['completedOrderId']}/items/{$fx['completedItemId']}/review",
            ['rating' => 5, 'comment' => 'Tamu'],
        )->assertStatus(401);

        $this->postJson(
            "/api/v1/orders/{$fx['completedOrderId']}/items/{$fx['completedItemId']}/review",
            ['rating' => 5, 'comment' => 'Staff tidak boleh'],
            $staffHeaders,
        )->assertStatus(403);

        // Customer lain mencoba mengulas pesanan customer pertama (IDOR -> 404)
        $this->postJson(
            "/api/v1/orders/{$fx['completedOrderId']}/items/{$fx['completedItemId']}/review",
            ['rating' => 5, 'comment' => 'IDOR'],
            $otherHeaders,
        )->assertStatus(404);

        // 2. Customer kedua mengonfirmasi pesanan shipped -> completed lalu kirim ulasan multipart dengan 2 foto
        $confirmRes = $this->withHeaders($otherHeaders)
            ->withBody('')
            ->call('POST', "/api/v1/orders/{$fx['shippedOrderId']}/confirm-received");
        $confirmRes->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($confirmRes)['data']['items'][0]['review']);

        $png1   = $this->createTempPngPath();
        $png2   = $this->createTempPngPath();
        $filesPayload = [
            'images' => [
                'name'     => ['daun1.png', 'daun2.png'],
                'type'     => ['image/png', 'image/png'],
                'tmp_name' => [$png1, $png2],
                'error'    => [UPLOAD_ERR_OK, UPLOAD_ERR_OK],
                'size'     => [(int) filesize($png1), (int) filesize($png2)],
            ],
        ];
        $_FILES = $filesPayload;
        Services::superglobals()->setFilesArray($filesPayload);
        $_POST = [
            'rating'  => '5',
            'comment' => 'Tanaman mulus banget dan segar!',
        ];

        $multipartRes = $this->withHeaders(array_merge($otherHeaders, ['Content-Type' => 'multipart/form-data']))
            ->withBody('')
            ->call('POST', "/api/v1/orders/{$fx['shippedOrderId']}/items/{$fx['shippedItemId']}/review", $_POST);
        $multipartRes->assertStatus(201);
        $multipartBody = $this->decodeJsonResponse($multipartRes)['data'];
        $this->assertSame(5, $multipartBody['rating']);
        $this->assertCount(2, $multipartBody['images']);
        $_FILES = [];
        $_POST  = [];
        Services::superglobals()->setFilesArray([]);

        // 3. Customer pertama kirim ulasan JSON rating 3 tanpa foto
        $jsonReviewRes = $this->postJson(
            "/api/v1/orders/{$fx['completedOrderId']}/items/{$fx['completedItemId']}/review",
            ['rating' => 3, 'comment' => 'Pengiriman agak lambat tapi tanaman hidup.'],
            $custHeaders,
        );
        $jsonReviewRes->assertStatus(201);
        $reviewToHideId = (int) $this->decodeJsonResponse($jsonReviewRes)['data']['id'];

        // 4. Verifikasi OrderDto menyematkan `review` pada GET /orders/{id} dan GET /orders
        $orderDetailRes = $this->getJson("/api/v1/orders/{$fx['shippedOrderId']}", $otherHeaders);
        $orderDetailRes->assertStatus(200);
        $orderDetailItem = $this->decodeJsonResponse($orderDetailRes)['data']['items'][0];
        $this->assertNotNull($orderDetailItem['review']);
        $this->assertSame(5, $orderDetailItem['review']['rating']);
        $this->assertCount(2, $orderDetailItem['review']['images']);

        // 5. Etalase Publik (Guest): rating_avg = 4.00, review_count = 2, nama pembeli dimask tanpa PII
        $detailRes = $this->getJson("/api/v1/products/{$fx['productSlug']}");
        $detailRes->assertStatus(200);
        $detailData = $this->decodeJsonResponse($detailRes)['data'];
        $this->assertEquals(4.0, $detailData['rating_avg']);
        $this->assertSame(2, $detailData['review_count']);
        $this->assertSame(1, $detailData['rating_breakdown']['5']);
        $this->assertSame(1, $detailData['rating_breakdown']['3']);
        $this->assertCount(2, $detailData['recent_reviews']);
        $this->assertArrayNotHasKey('user_id', $detailData['recent_reviews'][0]);
        $this->assertArrayNotHasKey('is_hidden', $detailData['recent_reviews'][0]);
        $this->assertStringContainsString('*', $detailData['recent_reviews'][0]['reviewer_name']);

        $publicListRes = $this->getJson("/api/v1/products/{$fx['productSlug']}/reviews?with_photos=1");
        $publicListRes->assertStatus(200);
        $publicReviews = $this->decodeJsonResponse($publicListRes)['data'];
        $this->assertCount(1, $publicReviews);
        $this->assertSame(5, $publicReviews[0]['rating']);

        // 6. Admin: Customer ditolak (403); Staff & Owner bisa baca GET /admin/reviews; HANYA Owner bisa hide!
        $this->getJson('/api/v1/admin/reviews', $custHeaders)->assertStatus(403);
        $staffListRes = $this->getJson('/api/v1/admin/reviews', $staffHeaders);
        $staffListRes->assertStatus(200);
        $this->assertCount(2, $this->decodeJsonResponse($staffListRes)['data']);

        $staffHideRes = $this->withHeaders(array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $staffHeaders))
            ->withBody(json_encode(['is_hidden' => true, 'hidden_reason' => 'Staff mencoba sembunyikan'], JSON_THROW_ON_ERROR))
            ->call('PATCH', "/api/v1/admin/owner/reviews/{$reviewToHideId}/visibility");
        $staffHideRes->assertStatus(403);

        $ownerHideRes = $this->withHeaders(array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $ownerHeaders))
            ->withBody(json_encode(['is_hidden' => true, 'hidden_reason' => 'Keluhan tidak relevan dengan produk.'], JSON_THROW_ON_ERROR))
            ->call('PATCH', "/api/v1/admin/owner/reviews/{$reviewToHideId}/visibility");
        $ownerHideRes->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($ownerHideRes)['data']['is_hidden']);

        // Setelah disembunyikan Owner, rating publik produk langsung menjadi 5.0 (count = 1)
        $detailAfterHide = $this->decodeJsonResponse($this->getJson("/api/v1/products/{$fx['productSlug']}"))['data'];
        $this->assertEquals(5.0, $detailAfterHide['rating_avg']);
        $this->assertSame(1, $detailAfterHide['review_count']);
        $this->assertCount(1, $detailAfterHide['recent_reviews']);

        // Jika kategori dinonaktifkan, endpoint publik GET /products/{slug}/reviews mengembalikan 404
        $this->conn->table('categories')->where('id', $fx['categoryId'])->update(['is_active' => 0]);
        $this->getJson("/api/v1/products/{$fx['productSlug']}/reviews")->assertStatus(404);
    }
}
