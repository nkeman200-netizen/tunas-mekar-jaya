<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Services\Catalog\CatalogSlugGenerator;
use App\Services\Catalog\LocalProductImageStorage;
use CodeIgniter\HTTP\Files\UploadedFile;
use CodeIgniter\Test\CIUnitTestCase;

final class AdminCatalogSlugAndStorageTest extends CIUnitTestCase
{
    private string $tempDir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->tempDir = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'tmj_img_test_' . bin2hex(random_bytes(6));
        mkdir($this->tempDir, 0775, true);
    }

    protected function tearDown(): void
    {
        if (is_dir($this->tempDir)) {
            $files = glob($this->tempDir . DIRECTORY_SEPARATOR . '*');
            if (is_array($files)) {
                foreach ($files as $f) {
                    if (is_file($f)) {
                        @unlink($f);
                    }
                }
            }
            @rmdir($this->tempDir);
        }
        parent::tearDown();
    }

    public function testSlugGeneratorNormalizesAsciiHandlesEmojiFallbackAndLimitsLength(): void
    {
        $this->assertSame('monstera-deliciosa-variegata', CatalogSlugGenerator::slugify('  Monstera Deliciosa!! Variegata  ', 'produk', 160));
        $this->assertSame('produk', CatalogSlugGenerator::slugify('🌸🌿', 'produk', 160));
        $this->assertSame('kategori', CatalogSlugGenerator::slugify('   ---   ', 'kategori', 100));

        $long = CatalogSlugGenerator::slugify(str_repeat('anggrek-bulan-', 20), 'produk', 60);
        $this->assertLessThanOrEqual(60, strlen($long));
        $this->assertStringEndsNotWith('-', $long);
    }

    public function testLocalProductImageStorageAcceptsValidPngAndRejectsFakeMimeAndTraversalDelete(): void
    {
        $storage = new LocalProductImageStorage($this->tempDir, '/uploads/products');

        // 1x1 PNG valid
        $pngBytes = base64_decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            true,
        );
        $validTmp = $this->tempDir . DIRECTORY_SEPARATOR . 'source_valid.png';
        file_put_contents($validTmp, (string) $pngBytes);

        $uploaded = new UploadedFile($validTmp, 'tanaman.png', 'image/png', (int) filesize($validTmp), UPLOAD_ERR_OK);
        $storedUrl = $storage->store($uploaded);

        $this->assertMatchesRegularExpression('#^/uploads/products/[0-9a-f]{32}\.png$#', $storedUrl);
        $storedFilename = basename($storedUrl);
        $this->assertFileExists($this->tempDir . DIRECTORY_SEPARATOR . $storedFilename);

        // Hapus aman untuk file yang valid
        $storage->delete($storedUrl);
        $this->assertFileDoesNotExist($this->tempDir . DIRECTORY_SEPARATOR . $storedFilename);

        // Traversal delete & URL eksternal wajib diabaikan tanpa error/menghapus file lain
        $outsideFile = $this->tempDir . DIRECTORY_SEPARATOR . 'keep_me.txt';
        file_put_contents($outsideFile, 'safe');
        $storage->delete('/uploads/products/../keep_me.txt');
        $storage->delete('https://example.com/images/monstera.jpg');
        $this->assertFileExists($outsideFile);

        // Tolak file teks yang menyamar sebagai .jpg
        $fakeTmp = $this->tempDir . DIRECTORY_SEPARATOR . 'fake.jpg';
        file_put_contents($fakeTmp, '<?php echo "not an image"; ?>');
        $fakeUpload = new UploadedFile($fakeTmp, 'evil.jpg', 'image/jpeg', (int) filesize($fakeTmp), UPLOAD_ERR_OK);

        $this->expectException(ApiDomainException::class);
        $storage->store($fakeUpload);
    }
}
