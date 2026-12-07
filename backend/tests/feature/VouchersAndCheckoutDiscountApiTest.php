<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\CategoryModel;
use App\Models\ProductModel;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Database;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeMidtransGateway;

final class VouchersAndCheckoutDiscountApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    /** @var BaseConnection<object, object> */
    private BaseConnection $conn;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->conn = Database::connect($this->DBGroup);
        Services::injectMock('midtransGateway', new FakeMidtransGateway());
        Services::resetSingle('voucherService');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('orderCancellationService');
        Services::resetSingle('storefrontCatalogService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('midtransGateway');
        Services::resetSingle('voucherService');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('orderCancellationService');
        Services::resetSingle('storefrontCatalogService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testOwnerCrudToggleAndRbacStaffBlocked(): void
    {
        $owner    = $this->createUserFixture(['email' => 'owner_vc@example.com', 'role' => 'owner']);
        $staff    = $this->createUserFixture(['email' => 'staff_vc@example.com', 'role' => 'staff']);
        $customer = $this->createUserFixture(['email' => 'cust_vc@example.com', 'role' => 'customer']);

        $ownerToken    = $this->issueJwtForUserRow($owner);
        $staffToken    = $this->issueJwtForUserRow($staff);
        $customerToken = $this->issueJwtForUserRow($customer);

        $now     = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $payload = [
            'code'                => 'PROMO_TANAM',
            'name'                => 'Promo Tanaman Baru',
            'description'         => 'Diskon 20% maks 25rb',
            'discount_type'       => 'percentage',
            'discount_value'      => 20,
            'max_discount_amount' => 25000,
            'min_purchase'        => 50000,
            'quota'               => 10,
            'starts_at'           => $now->modify('-1 hour')->format(DATE_ATOM),
            'expires_at'          => $now->modify('+5 days')->format(DATE_ATOM),
        ];

        // Staff & Customer diblokir 403
        $staffRes = $this->withHeaders(['Authorization' => 'Bearer ' . $staffToken])
            ->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->post('/api/v1/admin/owner/vouchers');
        $staffRes->assertStatus(403);

        $custRes = $this->withHeaders(['Authorization' => 'Bearer ' . $customerToken])
            ->get('/api/v1/admin/owner/vouchers');
        $custRes->assertStatus(403);

        // Owner create 201
        $createRes = $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->post('/api/v1/admin/owner/vouchers');
        $createRes->assertStatus(201);
        $createdJson = json_decode($createRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $voucherId   = (int) $createdJson['data']['id'];

        // Create voucher lain tanpa underscore untuk menguji LIKE ESCAPE pada pencarian '_'
        $payload2 = $payload;
        $payload2['code'] = 'PROMOTANAM99';
        $payload2['name'] = 'Promo Tanpa Underscore';
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode($payload2, JSON_THROW_ON_ERROR))
            ->post('/api/v1/admin/owner/vouchers')
            ->assertStatus(201);

        // Search q='_' hanya cocok PROMO_TANAM (tidak cocok PROMOTANAM99)
        $listRes = $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->get('/api/v1/admin/owner/vouchers?status=active&q=_');
        $listRes->assertStatus(200);
        $listJson = json_decode($listRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertCount(1, $listJson['data']);
        $this->assertSame('PROMO_TANAM', $listJson['data'][0]['code']);

        // Search mengandung kutip tunggal & query array ?status[]=active ditolak 422 tanpa 500
        $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->get("/api/v1/admin/owner/vouchers?q='")
            ->assertStatus(200);
        $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->get('/api/v1/admin/owner/vouchers?status[]=active')
            ->assertStatus(422);

        // Toggle invalid non-bool ditolak 422
        $badToggle = $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode(['is_active' => 'false'], JSON_THROW_ON_ERROR))
            ->patch("/api/v1/admin/owner/vouchers/{$voucherId}/toggle");
        $badToggle->assertStatus(422);

        // Toggle tanpa body mem-flip ke nonaktif & filter inactive menemukan item
        $toggleRes = $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->withBody('')
            ->patch("/api/v1/admin/owner/vouchers/{$voucherId}/toggle");
        $toggleRes->assertStatus(200);
        $toggled = json_decode($toggleRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertFalse($toggled['data']['is_active']);

        // Update kuota & nama oleh Owner (200)
        $updatePayload           = $payload;
        $updatePayload['name']   = 'Promo Tanaman Updated';
        $updatePayload['quota']  = 25;
        $updatePayload['is_active'] = false;
        $updateRes = $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode($updatePayload, JSON_THROW_ON_ERROR))
            ->put("/api/v1/admin/owner/vouchers/{$voucherId}");
        $updateRes->assertStatus(200);
        $updatedJson = json_decode($updateRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('Promo Tanaman Updated', $updatedJson['data']['name']);
        $this->assertSame(25, $updatedJson['data']['quota']);

        $inactiveList = $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->withBody('')
            ->get('/api/v1/admin/owner/vouchers?status=inactive');
        $inactiveList->assertStatus(200);
        $inactiveJson = json_decode($inactiveList->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertCount(1, $inactiveJson['data']);
    }

    public function testCheckoutVoucherValidateReserveMidtransSyncAndCancelRestore(): void
    {
        $owner    = $this->createUserFixture(['email' => 'owner_chk@example.com', 'role' => 'owner']);
        $customer = $this->createUserFixture(['email' => 'cust_chk@example.com', 'role' => 'customer']);
        $ownerToken    = $this->issueJwtForUserRow($owner);
        $customerToken = $this->issueJwtForUserRow($customer);

        $catId = (int) (new CategoryModel())->insert([
            'name'       => 'Tanaman Hias',
            'slug'       => 'tanaman-hias',
            'is_active'  => 1,
            'sort_order' => 1,
        ]);
        $pid = (int) (new ProductModel())->insert([
            'category_id'             => $catId,
            'name'                    => 'Monstera King',
            'slug'                    => 'monstera-king',
            'description'             => 'Rimbun sehat',
            'price'                   => 100000,
            'stock'                   => 10,
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);

        $now = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'code'           => 'HEMAT20K',
            'name'           => 'Hemat 20 Ribu',
            'discount_type'  => 'fixed',
            'discount_value' => 20000,
            'min_purchase'   => 80000,
            'quota'          => 1,
            'starts_at'      => $now->modify('-1 hour')->format(DATE_ATOM),
            'expires_at'     => $now->modify('+2 days')->format(DATE_ATOM),
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/admin/owner/vouchers')
            ->assertStatus(201);

        // Customer validate-voucher tidak membocorkan field internal
        $valRes = $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'code'     => 'hemat20k',
            'subtotal' => 100000,
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout/validate-voucher');
        $valRes->assertStatus(200);
        $valJson = json_decode($valRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertTrue($valJson['data']['valid']);
        $this->assertSame(20000, $valJson['data']['discount_amount']);
        $this->assertSame(80000, $valJson['data']['estimated_total_after_discount']);
        $this->assertArrayNotHasKey('quota', $valJson['data']['voucher']);
        $this->assertArrayNotHasKey('used_count', $valJson['data']['voucher']);

        // Tolak subtotal melebihi batas atas MAX_AMOUNT_IDR pada validate-voucher (422, bebas int->float TypeError)
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'code'     => 'HEMAT20K',
            'subtotal' => 2000000000,
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout/validate-voucher')
            ->assertStatus(422);

        // Tolak multi-kode non-stackable (voucher_codes array & voucher_code berkoma)
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'mode'               => 'buy_now',
            'product_id'         => $pid,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_codes'      => ['HEMAT20K', 'LAINNYA'],
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout')
            ->assertStatus(422);

        $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'mode'               => 'buy_now',
            'product_id'         => $pid,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'HEMAT20K,LAIN',
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout')
            ->assertStatus(422);

        // Checkout sukses dengan HEMAT20K -> total_amount 80000 & used_count jadi 1
        $chkRes = $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'mode'               => 'buy_now',
            'product_id'         => $pid,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'HEMAT20K',
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout');
        $chkRes->assertStatus(201);
        $chkJson = json_decode($chkRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $orderId = (int) $chkJson['data']['id'];
        $this->assertSame(20000, $chkJson['data']['discount_amount']);
        $this->assertSame('HEMAT20K', $chkJson['data']['voucher_code']);
        $this->assertSame(80000, $chkJson['data']['total_amount']);

        // Pembayaran Snap token sinkron gross_amount 80000
        $payRes = $this->withHeaders(['Authorization' => 'Bearer ' . $customerToken])
            ->post("/api/v1/orders/{$orderId}/payment-token");
        $payRes->assertStatus(200);
        $payJson = json_decode($payRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame(80000, $payJson['data']['total_amount']);

        // Checkout kedua gagal 409 kuota habis
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'mode'               => 'buy_now',
            'product_id'         => $pid,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'HEMAT20K',
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout')
            ->assertStatus(409);

        // Cancel order pertama -> kuota pulih ke 0, bisa dipakai lagi
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode(['reason' => 'Berubah pikiran sebelum bayar'], JSON_THROW_ON_ERROR))
            ->post("/api/v1/orders/{$orderId}/cancel")
            ->assertStatus(200);

        $voucherRow = $this->conn->table('vouchers')->where('code', 'HEMAT20K')->get()->getRowArray();
        $this->assertSame(0, (int) $voucherRow['used_count']);
        $voucherId = (int) $voucherRow['id'];

        // Meski used_count sudah kembali 0 pasca cancel, code voucher immutable karena ada histori orders.voucher_id (409)
        $this->withHeaders([
            'Authorization' => 'Bearer ' . $ownerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'code'           => 'UBAHKODE',
            'name'           => 'Hemat 20 Ribu',
            'discount_type'  => 'fixed',
            'discount_value' => 20000,
            'min_purchase'   => 80000,
            'quota'          => 1,
            'starts_at'      => $now->modify('-1 hour')->format(DATE_ATOM),
            'expires_at'     => $now->modify('+2 days')->format(DATE_ATOM),
        ], JSON_THROW_ON_ERROR))
            ->put("/api/v1/admin/owner/vouchers/{$voucherId}")
            ->assertStatus(409);

        // Checkout ulang -> auto-cancel expired memulihkan used_count tepat 1x (idempoten)
        $chk2 = $this->withHeaders([
            'Authorization' => 'Bearer ' . $customerToken,
            'Content-Type'  => 'application/json',
        ])->withBody(json_encode([
            'mode'               => 'buy_now',
            'product_id'         => $pid,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'HEMAT20K',
        ], JSON_THROW_ON_ERROR))
            ->post('/api/v1/checkout');
        $chk2->assertStatus(201);
        $order2Id = (int) json_decode($chk2->getJSON(), true, 512, JSON_THROW_ON_ERROR)['data']['id'];

        $future = $now->modify('+2 hours');
        $paySvc = Services::orderPaymentService();
        $paySvc->expireUnpaidOrderAtomically($order2Id, $future);
        $paySvc->expireUnpaidOrderAtomically($order2Id, $future); // Panggil 2x -> used_count tetap pulih 1x
        $afterExpire = $this->conn->table('vouchers')->where('id', $voucherId)->get()->getRowArray();
        $this->assertSame(0, (int) $afterExpire['used_count']);
    }

    public function testStorefrontComplementaryAndRelatedPrioritizeInStockProducts(): void
    {
        $catPlant = (int) (new CategoryModel())->insert([
            'name'       => 'Tanaman Hias',
            'slug'       => 'tanaman-hias',
            'is_active'  => 1,
            'sort_order' => 1,
        ]);
        $catPot = (int) (new CategoryModel())->insert([
            'name'       => 'Pot & Pupuk',
            'slug'       => 'pot-pupuk',
            'is_active'  => 1,
            'sort_order' => 2,
        ]);

        $pm = new ProductModel();
        $pm->insert([
            'category_id'             => $catPlant,
            'name'                    => 'Calathea Orbifolia',
            'slug'                    => 'calathea-orbifolia',
            'description'             => 'Tanaman hias indoor',
            'price'                   => 95000,
            'stock'                   => 5,
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);
        // Pelengkap berstok
        $pm->insert([
            'category_id'             => $catPot,
            'name'                    => 'Pupuk NPK Daun Tersedia',
            'slug'                    => 'pupuk-npk-tersedia',
            'description'             => 'Nutrisi daun',
            'price'                   => 25000,
            'stock'                   => 12,
            'weight_grams'            => 300,
            'butuh_kemasan_protektif' => 0,
            'is_active'               => 1,
        ]);
        // Pelengkap ID lebih baru tetapi stok habis (0) -> harus berada di belakang yang berstok
        $pm->insert([
            'category_id'             => $catPot,
            'name'                    => 'Pot Terakota Habis',
            'slug'                    => 'pot-terakota-habis',
            'description'             => 'Pot habis',
            'price'                   => 35000,
            'stock'                   => 0,
            'weight_grams'            => 700,
            'butuh_kemasan_protektif' => 0,
            'is_active'               => 1,
        ]);

        $hiRes = $this->get('/api/v1/products/highlights');
        $hiRes->assertStatus(200);
        $hiJson = json_decode($hiRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $comp   = $hiJson['data']['complementary_products'];
        $this->assertNotEmpty($comp);
        $this->assertSame('pupuk-npk-tersedia', $comp[0]['slug']);

        $detRes = $this->get('/api/v1/products/calathea-orbifolia');
        $detRes->assertStatus(200);
        $detJson = json_decode($detRes->getJSON(), true, 512, JSON_THROW_ON_ERROR);
        $related = $detJson['data']['related_products'];
        $this->assertNotEmpty($related);
        $this->assertSame('pupuk-npk-tersedia', $related[0]['slug']);
    }
}
