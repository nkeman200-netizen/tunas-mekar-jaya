<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Models\CategoryModel;
use App\Models\ProductModel;
use App\Services\Catalog\LocalProductImageStorage;
use App\Services\Review\ReviewService;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\HTTP\Files\UploadedFile;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use Config\Database;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;

final class ReviewServiceTest extends CIUnitTestCase
{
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
        $this->tempStorageDir = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'tmj_rev_unit_' . bin2hex(random_bytes(6));
        mkdir($this->tempStorageDir, 0775, true);
    }

    protected function tearDown(): void
    {
        Services::resetSingle('reviewImageStorage');
        Services::resetSingle('reviewService');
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

    private function createService(): ReviewService
    {
        $storage = new LocalProductImageStorage($this->tempStorageDir, '/uploads/reviews');

        return new ReviewService($storage, $this->conn);
    }

    private function createValidPngFile(string $name = 'foto.png'): UploadedFile
    {
        $pngBytes = base64_decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            true,
        );
        $path = $this->tempStorageDir . DIRECTORY_SEPARATOR . 'src_' . bin2hex(random_bytes(4)) . '.png';
        file_put_contents($path, (string) $pngBytes);

        return new UploadedFile($path, $name, 'image/png', (int) filesize($path), UPLOAD_ERR_OK);
    }

    private function createCorruptFile(string $name = 'bad.png'): UploadedFile
    {
        $path = $this->tempStorageDir . DIRECTORY_SEPARATOR . 'src_bad_' . bin2hex(random_bytes(4)) . '.png';
        file_put_contents($path, 'not-an-image-bytes');

        return new UploadedFile($path, $name, 'image/png', (int) filesize($path), UPLOAD_ERR_OK);
    }

    /**
     * @return array{userId: int, ownerId: int, productId: int, orderId: int, orderItemId: int}
     */
    private function seedCompletedOrderItemFixture(string $status = 'completed', bool $softDeleteProduct = false): array
    {
        $customer = $this->createUserFixture(['role' => 'customer', 'name' => 'Rina Anggraini']);
        $owner    = $this->createUserFixture(['role' => 'owner', 'name' => 'Pak Hendra']);
        $userId   = (int) $customer['id'];
        $ownerId  = (int) $owner['id'];

        $catId = (int) (new CategoryModel())->insert([
            'name'      => 'Aroid',
            'slug'      => 'aroid-' . bin2hex(random_bytes(3)),
            'is_active' => 1,
        ]);

        $productId = (int) (new ProductModel())->insert([
            'category_id'             => $catId,
            'name'                    => 'Monstera Thai Constellation',
            'slug'                    => 'monstera-' . bin2hex(random_bytes(3)),
            'description'             => 'Daun varigata sehat.',
            'price'                   => 150000,
            'stock'                   => 5,
            'weight_grams'            => 700,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);

        if ($softDeleteProduct) {
            $this->conn->table('products')->where('id', $productId)->update([
                'deleted_at' => '2026-12-07 01:00:00',
                'is_active'  => 0,
            ]);
        }

        $now = '2026-12-07 02:00:00';
        $this->conn->table('orders')->insert([
            'order_code'               => 'TMJ-REV-' . bin2hex(random_bytes(3)),
            'user_id'                  => $userId,
            'fulfillment_method'       => 'pickup',
            'status'                   => $status,
            'payment_status'           => 'paid',
            'subtotal'                 => 150000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 0,
            'total_amount'             => 150000,
            'total_weight_grams'       => 700,
            'expires_at'               => '2026-12-07 03:00:00',
            'created_at'               => $now,
            'updated_at'               => $now,
        ]);
        $orderId = (int) $this->conn->insertID();

        $this->conn->table('order_items')->insert([
            'order_id'                => $orderId,
            'product_id'              => $productId,
            'product_name'            => 'Monstera Thai Constellation',
            'product_slug'            => 'monstera-thai',
            'unit_price'              => 150000,
            'weight_grams'            => 700,
            'butuh_kemasan_protektif' => 1,
            'packaging_fee_per_unit'  => 0,
            'quantity'                => 1,
            'line_subtotal'           => 150000,
            'line_packaging_fee'      => 0,
            'created_at'              => $now,
        ]);
        $orderItemId = (int) $this->conn->insertID();

        return [
            'userId'      => $userId,
            'ownerId'     => $ownerId,
            'productId'   => $productId,
            'orderId'     => $orderId,
            'orderItemId' => $orderItemId,
        ];
    }

    public function testSubmitReviewWith3PhotosSanitizesCommentRecalculatesRatingAndProtectsSoftDeletedProduct(): void
    {
        $fx  = $this->seedCompletedOrderItemFixture('completed', true);
        $svc = $this->createService();

        $created = $svc->submitReview(
            $fx['userId'],
            $fx['orderId'],
            $fx['orderItemId'],
            5,
            "<script>alert(1)</script>Daun segar <3 & sehat sekali!\x00",
            [
                $this->createValidPngFile('1.png'),
                $this->createValidPngFile('2.png'),
                $this->createValidPngFile('3.png'),
            ],
        );

        $this->assertSame(5, $created['rating']);
        $this->assertSame('alert(1)Daun segar <3 & sehat sekali!', $created['comment']);
        $this->assertCount(3, $created['images']);

        // Verifikasi timestamp created_at disimpan dalam UTC (bukan Asia/Jakarta +7 jam ke depan)
        $createdEpoch = strtotime((string) $created['created_at']);
        $this->assertNotFalse($createdEpoch);
        $this->assertLessThanOrEqual(60, abs(time() - $createdEpoch));

        $prod = $this->conn->table('products')->where('id', $fx['productId'])->get()->getRowArray();
        $this->assertSame('5.00', (string) $prod['rating_avg']);
        $this->assertSame(1, (int) $prod['review_count']);
    }

    public function testExceeding3PhotosOrCorruptSecondPhotoCleansUpAllStoredFilesZeroOrphan(): void
    {
        $fx  = $this->seedCompletedOrderItemFixture('completed', false);
        $svc = $this->createService();

        // 1. 4 foto -> ditolak 422 sebelum menyimpan ke disk
        try {
            $svc->submitReview(
                $fx['userId'],
                $fx['orderId'],
                $fx['orderItemId'],
                4,
                'Bagus',
                [
                    $this->createValidPngFile('1.png'),
                    $this->createValidPngFile('2.png'),
                    $this->createValidPngFile('3.png'),
                    $this->createValidPngFile('4.png'),
                ],
            );
            $this->fail('Seharusnya menolak > 3 foto.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
            $this->assertSame('VALIDATION_ERROR', $e->getErrorCode());
        }

        // 2. Foto 1 valid, foto 2 korup -> foto 1 hasil store harus terhapus bersih
        try {
            $svc->submitReview(
                $fx['userId'],
                $fx['orderId'],
                $fx['orderItemId'],
                4,
                'Bagus',
                [
                    $this->createValidPngFile('ok.png'),
                    $this->createCorruptFile('corrupt.png'),
                ],
            );
            $this->fail('Seharusnya menolak foto ke-2 yang korup.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
            $this->assertArrayHasKey('images', $e->getErrors() ?? []);
        }

        // Pastikan tidak ada file tujuan berpola 32 hex tertinggal di $tempStorageDir
        $storedFiles = glob($this->tempStorageDir . DIRECTORY_SEPARATOR . '[0-9a-f]*.png') ?: [];
        $this->assertCount(0, $storedFiles);
    }

    public function testDuplicateSubmitAndNonCompletedOrderLeaveZeroOrphanFilesAndHideModerationRecalculatesRating(): void
    {
        $pending = $this->seedCompletedOrderItemFixture('processing', false);
        $svc     = $this->createService();

        try {
            $svc->submitReview(
                $pending['userId'],
                $pending['orderId'],
                $pending['orderItemId'],
                5,
                'Belum selesai',
                [$this->createValidPngFile('pending.png')],
            );
            $this->fail('Order berstatus processing harus ditolak.');
        } catch (ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('ORDER_NOT_COMPLETED', $e->getErrorCode());
        }

        $fx = $this->seedCompletedOrderItemFixture('completed', false);
        $r1 = $svc->submitReview($fx['userId'], $fx['orderId'], $fx['orderItemId'], 4, 'Mantap', []);
        $this->assertSame(4, $r1['rating']);

        // Coba ulas ulang item yang sama sambil menyertakan foto -> harus 409 & 0 orphan file
        try {
            $svc->submitReview(
                $fx['userId'],
                $fx['orderId'],
                $fx['orderItemId'],
                1,
                'Spam',
                [$this->createValidPngFile('dup.png')],
            );
            $this->fail('Duplicate review harus 409.');
        } catch (ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('REVIEW_ALREADY_EXISTS', $e->getErrorCode());
        }
        $storedFiles = glob($this->tempStorageDir . DIRECTORY_SEPARATOR . '[0-9a-f]*.png') ?: [];
        $this->assertCount(0, $storedFiles);

        // Moderasi hide wajib alasan min 5 char; setelah hide rating kembali 0.00 & count 0
        try {
            $svc->moderateVisibility($fx['ownerId'], (int) $r1['id'], true, 'ab');
            $this->fail('Alasan moderasi < 5 char harus 422.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }

        $hidden = $svc->moderateVisibility($fx['ownerId'], (int) $r1['id'], true, 'Mengandung kata kasar / spam.');
        $this->assertTrue($hidden['is_hidden']);
        $this->assertSame('Mengandung kata kasar / spam.', $hidden['hidden_reason']);

        $prodAfterHide = $this->conn->table('products')->where('id', $fx['productId'])->get()->getRowArray();
        $this->assertSame('0.00', (string) $prodAfterHide['rating_avg']);
        $this->assertSame(0, (int) $prodAfterHide['review_count']);

        // Unhide mengembalikan rating & membersihkan hidden_reason
        $unhidden = $svc->moderateVisibility($fx['ownerId'], (int) $r1['id'], false, null);
        $this->assertFalse($unhidden['is_hidden']);
        $this->assertNull($unhidden['hidden_reason']);
        $this->assertNull($unhidden['hidden_by']);

        $prodAfterUnhide = $this->conn->table('products')->where('id', $fx['productId'])->get()->getRowArray();
        $this->assertSame('4.00', (string) $prodAfterUnhide['rating_avg']);
        $this->assertSame(1, (int) $prodAfterUnhide['review_count']);
    }
}
