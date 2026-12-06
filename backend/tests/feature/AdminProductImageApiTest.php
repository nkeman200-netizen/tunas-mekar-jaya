<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\CategoryModel;
use App\Models\ProductModel;
use App\Services\Catalog\LocalProductImageStorage;
use CodeIgniter\HTTP\Files\UploadedFile;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;

final class AdminProductImageApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private string $tempStorageDir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->tempStorageDir = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'tmj_prod_img_' . bin2hex(random_bytes(6));
        mkdir($this->tempStorageDir, 0775, true);
        Services::injectMock('productImageStorage', new LocalProductImageStorage($this->tempStorageDir, '/uploads/products'));
        Services::resetSingle('adminProductImageService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('productImageStorage');
        Services::resetSingle('adminProductImageService');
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

    private function createProductFixture(string $suffix = 'a'): int
    {
        $catId = (int) (new CategoryModel())->insert([
            'name'      => 'Kategori ' . $suffix,
            'slug'      => 'kategori-' . $suffix . '-' . bin2hex(random_bytes(3)),
            'is_active' => 1,
        ]);

        return (int) (new ProductModel())->insert([
            'category_id'             => $catId,
            'name'                    => 'Produk ' . $suffix,
            'slug'                    => 'produk-' . $suffix . '-' . bin2hex(random_bytes(3)),
            'description'             => 'Deskripsi produk ' . $suffix,
            'price'                   => 50000,
            'stock'                   => 5,
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);
    }

    private function createValidPngFile(string $name = 'sample.png'): UploadedFile
    {
        $pngBytes = base64_decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            true,
        );
        $path = $this->tempStorageDir . DIRECTORY_SEPARATOR . 'src_' . bin2hex(random_bytes(4)) . '.png';
        file_put_contents($path, (string) $pngBytes);

        return new UploadedFile($path, $name, 'image/png', (int) filesize($path), UPLOAD_ERR_OK);
    }

    public function testUploadSetPrimaryAutoPromoteOnDeleteEnforceLimit5AndAntiIdor(): void
    {
        $staff      = $this->createUserFixture(['role' => 'staff']);
        $headers    = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $productId  = $this->createProductFixture('main');
        $otherId    = $this->createProductFixture('other');
        $imageSvc   = Services::adminProductImageService();

        // 1. Upload foto pertama (meski is_primary=false, wajib dipaksa is_primary=true)
        $img1 = $imageSvc->uploadImage($productId, $this->createValidPngFile('1.png'), false);
        $this->assertTrue($img1['is_primary']);
        $this->assertSame(0, $img1['sort_order']);
        $this->assertFileExists($this->tempStorageDir . DIRECTORY_SEPARATOR . basename($img1['image_url']));

        // 2. Upload foto kedua (tidak otomatis primary)
        $img2 = $imageSvc->uploadImage($productId, $this->createValidPngFile('2.png'), false);
        $this->assertFalse($img2['is_primary']);
        $this->assertSame(1, $img2['sort_order']);

        // 3. PATCH set primary via HTTP endpoint
        $setPrimaryRes = $this->withHeaders($headers)
            ->withBody('')
            ->call('PATCH', "/api/v1/admin/products/{$productId}/images/{$img2['id']}/primary");
        $setPrimaryRes->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($setPrimaryRes)['data']['is_primary']);

        // 4. Cross-product IDOR -> 404 NOT_FOUND
        $idorRes = $this->withHeaders($headers)
            ->withBody('')
            ->call('PATCH', "/api/v1/admin/products/{$otherId}/images/{$img2['id']}/primary");
        $idorRes->assertStatus(404);

        // 5. Hapus foto primary (img2) -> img1 dipromosikan kembali & file fisik img2 dihapus
        $img2Path = $this->tempStorageDir . DIRECTORY_SEPARATOR . basename($img2['image_url']);
        $delRes   = $this->withHeaders($headers)
            ->withBody('')
            ->call('DELETE', "/api/v1/admin/products/{$productId}/images/{$img2['id']}");
        $delRes->assertStatus(200);
        $this->assertFileDoesNotExist($img2Path);

        $detail = $this->getJson("/api/v1/admin/products/{$productId}", $headers);
        $detail->assertStatus(200);
        $images = $this->decodeJsonResponse($detail)['data']['images'];
        $this->assertCount(1, $images);
        $this->assertSame($img1['id'], $images[0]['id']);
        $this->assertTrue($images[0]['is_primary']);

        // 6. Penuhi kuota 5 foto lalu foto ke-6 ditolak 422 IMAGE_LIMIT_EXCEEDED
        for ($i = 0; $i < 4; $i++) {
            $imageSvc->uploadImage($productId, $this->createValidPngFile("extra_{$i}.png"), false);
        }

        try {
            $imageSvc->uploadImage($productId, $this->createValidPngFile('sixth.png'), false);
            $this->fail('Foto ke-6 wajib ditolak dengan IMAGE_LIMIT_EXCEEDED.');
        } catch (\App\Exceptions\ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
            $this->assertSame('IMAGE_LIMIT_EXCEEDED', $e->getErrorCode());
        }

        // 7. HTTP endpoint upload tanpa berkas image -> 422 VALIDATION_ERROR & RBAC Customer -> 403
        $missingFileRes = $this->withHeaders($headers)
            ->withBody('')
            ->call('POST', "/api/v1/admin/products/{$productId}/images");
        $missingFileRes->assertStatus(422);
        $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($missingFileRes)['code']);

        $customer = $this->createUserFixture(['role' => 'customer']);
        $forbiddenRes = $this->withHeaders(['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)])
            ->withBody('')
            ->call('POST', "/api/v1/admin/products/{$productId}/images");
        $forbiddenRes->assertStatus(403);

        // 8. Produk terarsip menolak upload & mutasi foto dengan 409 PRODUCT_ARCHIVED tanpa meninggalkan orphan file
        Services::adminProductService()->softDelete($productId);
        $filesBefore = glob($this->tempStorageDir . DIRECTORY_SEPARATOR . '*.png') ?: [];
        try {
            $imageSvc->uploadImage($productId, $this->createValidPngFile('archived.png'), false);
            $this->fail('Upload pada produk arsip wajib ditolak 409.');
        } catch (\App\Exceptions\ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('PRODUCT_ARCHIVED', $e->getErrorCode());
        }
        $filesAfter = glob($this->tempStorageDir . DIRECTORY_SEPARATOR . '*.png') ?: [];
        $this->assertCount(count($filesBefore), $filesAfter);
    }
}
