<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use CodeIgniter\Test\TestResponse;
use Config\Database;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeMidtransGateway;
use Tests\Support\FakeRegionGateway;
use Tests\Support\FakeShippingRateGateway;

/**
 * Uji integrasi end-to-end lintas aktor (Owner, Staff, Customer 1, Customer 2)
 * memverifikasi seluruh perjalanan bisnis UJ-1 hingga UJ-5 secara berkesinambungan.
 */
final class EndToEndJourneysApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    private const WEBHOOK_SERVER_KEY = 'SB-Mid-server-E2E-TEST-2026';

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    /** @var BaseConnection<object, object> */
    private BaseConnection $conn;
    private FakeRegionGateway $fakeRegion;
    private FakeShippingRateGateway $fakeShipping;
    private FakeMidtransGateway $fakeMidtrans;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->setTestEnv('MIDTRANS_SERVER_KEY', self::WEBHOOK_SERVER_KEY);
        $this->conn = Database::connect($this->DBGroup);

        $this->fakeRegion   = new FakeRegionGateway();
        $this->fakeShipping = new FakeShippingRateGateway();
        $this->fakeMidtrans = new FakeMidtransGateway();

        Services::injectMock('regionGateway', $this->fakeRegion);
        Services::injectMock('shippingRateGateway', $this->fakeShipping);
        Services::injectMock('midtransGateway', $this->fakeMidtrans);
        $this->resetSharedServices();
    }

    protected function tearDown(): void
    {
        Services::resetSingle('regionGateway');
        Services::resetSingle('shippingRateGateway');
        Services::resetSingle('midtransGateway');
        Services::resetSingle('otpMailer');
        $this->resetSharedServices();
        $this->setTestEnv('MIDTRANS_SERVER_KEY', null);
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testFullEndToEndJourneysUj1ThroughUj5AcrossAllActors(): void
    {
        // =====================================================================
        // FASE A: Owner Setup Toko, Staf, Voucher, & Verifikasi RBAC Staf (UJ-5)
        // =====================================================================
        $owner = $this->createUserFixture([
            'role'  => 'owner',
            'name'  => 'Bapak Hendra Owner',
            'email' => 'owner.e2e@example.com',
        ]);
        $hdrOwner = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // Owner atur asal pengiriman & biaya kemasan protektif Rp10.000/unit
        $settingsRes = $this->putJson('/api/v1/admin/store-settings', [
            'store_name'               => 'Tunas Mekar Jaya Pusat',
            'origin_province_id'       => 10,
            'origin_city_id'           => 101,
            'origin_subdistrict_id'    => 1001,
            'origin_label'             => 'Cilacap Selatan, Kab. Cilacap, Jawa Tengah',
            'protective_packaging_fee' => 10000,
            'whatsapp_number'          => '081234567890',
            'store_address'            => 'Jl. Kebon Raya No. 5, Cilacap Selatan',
        ], $hdrOwner);
        $settingsRes->assertStatus(200);
        self::assertSame(10000, $this->decodeJsonResponse($settingsRes)['data']['protective_packaging_fee']);

        // Owner membuat akun Staff baru & Staff login melalui HTTP Auth
        $createStaffRes = $this->postJson('/api/v1/admin/staff', [
            'name'     => 'Siti Operasional',
            'email'    => 'siti.staff@example.com',
            'phone'    => '081299990001',
            'password' => 'StaffMekar#2026',
        ], $hdrOwner);
        $createStaffRes->assertStatus(201);

        $staffLoginRes = $this->postJson('/api/v1/auth/login', [
            'email'    => 'siti.staff@example.com',
            'password' => 'StaffMekar#2026',
        ]);
        $staffLoginRes->assertStatus(200);
        $hdrStaff = [
            'Authorization' => 'Bearer ' . $this->decodeJsonResponse($staffLoginRes)['data']['access_token'],
        ];

        // Isolasi RBAC (RULE-11): Staff ditolak 403 di 6 endpoint eksklusif Owner
        $this->getJson('/api/v1/admin/store-settings', $hdrStaff)->assertStatus(403);
        $this->getJson('/api/v1/admin/staff', $hdrStaff)->assertStatus(403);
        $this->getJson('/api/v1/admin/owner/vouchers', $hdrStaff)->assertStatus(403);
        $this->getJson('/api/v1/admin/owner/cancellations', $hdrStaff)->assertStatus(403);
        $this->patchJson('/api/v1/admin/owner/reviews/1/visibility', ['is_hidden' => true], $hdrStaff)->assertStatus(403);
        $this->getJson('/api/v1/admin/owner/reports/sales', $hdrStaff)->assertStatus(403);

        // Owner menerbitkan voucher PANEN20K (quota 5) dan LIMIT1 (quota 1)
        $nowUtc    = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $startsAt  = $nowUtc->modify('-1 hour')->format(DATE_ATOM);
        $expiresAt = $nowUtc->modify('+7 days')->format(DATE_ATOM);

        $this->postJson('/api/v1/admin/owner/vouchers', [
            'code'           => 'PANEN20K',
            'name'           => 'Panen Hemat 20 Ribu',
            'discount_type'  => 'fixed',
            'discount_value' => 20000,
            'min_purchase'   => 100000,
            'quota'          => 5,
            'starts_at'      => $startsAt,
            'expires_at'     => $expiresAt,
        ], $hdrOwner)->assertStatus(201);

        $limitVoucherRes = $this->postJson('/api/v1/admin/owner/vouchers', [
            'code'                => 'LIMIT1',
            'name'                => 'Diskon Terbatas 10%',
            'discount_type'       => 'percentage',
            'discount_value'      => 10,
            'max_discount_amount' => 15000,
            'min_purchase'        => 50000,
            'quota'               => 1,
            'starts_at'           => $startsAt,
            'expires_at'          => $expiresAt,
        ], $hdrOwner);
        $limitVoucherRes->assertStatus(201);
        $limitVoucherId = (int) $this->decodeJsonResponse($limitVoucherRes)['data']['id'];

        // =====================================================================
        // FASE B: Staff Kelola Katalog & Customer 1 Register + OTP Reset (UJ-4, FR-2)
        // =====================================================================
        $catRes = $this->postJson('/api/v1/admin/categories', [
            'name'        => 'Tanaman Hias & Perlengkapan',
            'description' => 'Koleksi segar Tunas Mekar Jaya',
            'is_active'   => true,
        ], $hdrStaff);
        $catRes->assertStatus(201);
        $catId = (int) $this->decodeJsonResponse($catRes)['data']['id'];

        $plantRes = $this->postJson('/api/v1/admin/products', [
            'category_id'             => $catId,
            'name'                    => 'Monstera King Deliciosa',
            'description'             => 'Tanaman daun berlubang dewasa sehat.',
            'price'                   => 150000,
            'stock'                   => 6,
            'weight_grams'            => 1000,
            'pot_size'                => 'Pot 25 cm',
            'leaf_condition'          => '6 daun rimbun',
            'growing_medium'          => 'Sekam bakar & perlite',
            'care_tips'               => 'Cahaya tidak langsung.',
            'butuh_kemasan_protektif' => true,
            'is_active'               => true,
        ], $hdrStaff);
        $plantRes->assertStatus(201);
        $plantData = $this->decodeJsonResponse($plantRes)['data'];
        $plantId   = (int) $plantData['id'];
        $plantSlug = (string) $plantData['slug'];

        $potRes = $this->postJson('/api/v1/admin/products', [
            'category_id'             => $catId,
            'name'                    => 'Pot Terakota Klasik',
            'description'             => 'Pot tanah liat berpori.',
            'price'                   => 50000,
            'stock'                   => 10,
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => false,
            'is_active'               => true,
        ], $hdrStaff);
        $potRes->assertStatus(201);
        $potId = (int) $this->decodeJsonResponse($potRes)['data']['id'];

        $archivedProdRes = $this->postJson('/api/v1/admin/products', [
            'category_id'             => $catId,
            'name'                    => 'Bibit Calathea Lama',
            'description'             => 'Varian musiman yang akan diarsipkan.',
            'price'                   => 80000,
            'stock'                   => 4,
            'weight_grams'            => 400,
            'butuh_kemasan_protektif' => true,
            'is_active'               => true,
        ], $hdrStaff);
        $archivedProdRes->assertStatus(201);
        $archivedProdId = (int) $this->decodeJsonResponse($archivedProdRes)['data']['id'];

        // Customer 1 registrasi & uji alur Lupa Kata Sandi OTP (FR-2)
        $reg1 = $this->postJson('/api/v1/auth/register', [
            'name'     => 'Rina Pembeli Satu',
            'email'    => 'rina.satu@example.com',
            'password' => 'RinaAwal#2026',
            'phone'    => '081211112222',
        ]);
        $reg1->assertStatus(201);
        $oldToken1 = (string) $this->decodeJsonResponse($reg1)['data']['access_token'];

        $mailer = $this->createCapturingOtpMailer();
        Services::injectMock('otpMailer', $mailer);
        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'rina.satu@example.com',
        ])->assertStatus(200);
        self::assertCount(1, $mailer->sent);
        $otpCode = $mailer->sent[0]['otp'];

        $this->postJson('/api/v1/auth/reset-password', [
            'email'        => 'rina.satu@example.com',
            'otp'          => $otpCode,
            'new_password' => 'RinaBaru#2026',
        ])->assertStatus(200);

        // Token lama otomatis dicabut (401) dan Customer 1 login dengan kata sandi baru
        $this->getJson('/api/v1/auth/me', ['Authorization' => 'Bearer ' . $oldToken1])->assertStatus(401);
        $login1 = $this->postJson('/api/v1/auth/login', [
            'email'    => 'rina.satu@example.com',
            'password' => 'RinaBaru#2026',
        ]);
        $login1->assertStatus(200);
        $hdrCust1 = [
            'Authorization' => 'Bearer ' . $this->decodeJsonResponse($login1)['data']['access_token'],
        ];

        // =====================================================================
        // FASE C: UJ-1 Ekspedisi + Kemasan Protektif + Voucher + Snap Retry (-R2)
        //         + Webhook Idempotent + Notif + Resi + Ulasan + Arsip Produk
        // =====================================================================
        $addrRes = $this->postJson('/api/v1/addresses', [
            'label'           => 'Rumah Utama',
            'recipient_name'  => 'Rina Pembeli Satu',
            'recipient_phone' => '081211112222',
            'province_id'     => 10,
            'city_id'         => 101,
            'subdistrict_id'  => 1001,
            'postal_code'     => '53211',
            'full_address'    => 'Jl. Anggrek No. 88',
            'handling_notes'  => 'Letakkan di tempat teduh',
            'is_default'      => true,
        ], $hdrCust1);
        $addrRes->assertStatus(201);
        $addressId = (int) $this->decodeJsonResponse($addrRes)['data']['id'];

        $this->postJson('/api/v1/device-tokens', [
            'token'    => str_repeat('fcm_e2e_tok_', 3),
            'platform' => 'android',
        ], $hdrCust1)->assertStatus(200);

        $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 1], $hdrCust1)->assertStatus(201);
        $this->postJson('/api/v1/cart/items', ['product_id' => $potId, 'quantity' => 1], $hdrCust1)->assertStatus(201);
        $cartRes  = $this->postJson('/api/v1/cart/items', ['product_id' => $archivedProdId, 'quantity' => 1], $hdrCust1);
        $cartRes->assertStatus(201);
        $cartItemIds = array_map(
            static fn (array $item): int => (int) $item['id'],
            $this->decodeJsonResponse($cartRes)['data']['items'],
        );

        // Cek ongkir & kemasan protektif (2 produk protektif * 10000 = 20000; Pot = 0)
        $ratesRes = $this->postJson('/api/v1/shipping/rates', [
            'address_id'    => $addressId,
            'mode'          => 'cart',
            'cart_item_ids' => $cartItemIds,
            'couriers'      => ['jne'],
        ], $hdrCust1);
        $ratesRes->assertStatus(200);
        $ratesData = $this->decodeJsonResponse($ratesRes)['data'];
        self::assertSame(20000, $ratesData['protective_packaging_fee']);
        self::assertSame(1900, $ratesData['total_weight_grams']);
        self::assertSame(18000, $ratesData['rates'][0]['cost']);

        // Validasi voucher PANEN20K (subtotal 280.000 -> diskon 20.000)
        $valVoucher = $this->postJson('/api/v1/checkout/validate-voucher', [
            'code'     => 'PANEN20K',
            'subtotal' => 280000,
        ], $hdrCust1);
        $valVoucher->assertStatus(200);
        self::assertSame(20000, $this->decodeJsonResponse($valVoucher)['data']['discount_amount']);

        // Checkout Ekspedisi + Voucher PANEN20K -> total = 280000 + 18000 + 20000 - 20000 = 298000
        $order1Res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'cart',
            'cart_item_ids'      => $cartItemIds,
            'fulfillment_method' => 'expedition',
            'address_id'         => $addressId,
            'courier_code'       => 'jne',
            'courier_service'    => 'REG',
            'voucher_code'       => 'PANEN20K',
            'handling_notes'     => 'Jangan dibanting',
        ], $hdrCust1);
        $order1Res->assertStatus(201);
        $order1     = $this->decodeJsonResponse($order1Res)['data'];
        $order1Id   = (int) $order1['id'];
        $order1Code = (string) $order1['order_code'];
        self::assertSame(298000, $order1['total_amount']);
        self::assertSame('pending_payment', $order1['status']);
        self::assertSame(5, $this->getProductStock($plantId));

        // Minta token pertama (attempt 1 = order_code)
        $tok1Res = $this->postJson("/api/v1/orders/{$order1Id}/payment-token", [], $hdrCust1);
        $tok1Res->assertStatus(200);

        // Signature Webhook palsu wajib ditolak 401
        $badHookPayload             = $this->signedWebhookPayload($order1Code, '200', '298000.00', 'settlement', 'tx-bad');
        $badHookPayload['signature_key'] = str_repeat('a', 128);
        $this->postJson('/api/v1/webhooks/midtrans', $badHookPayload)->assertStatus(401);

        // Simulasi pembayaran gagal (deny) -> stok tetap terkunci, user tekan "Ubah Metode" (-R2)
        $this->postJson(
            '/api/v1/webhooks/midtrans',
            $this->signedWebhookPayload($order1Code, '202', '298000.00', 'deny', 'tx-e2e-deny', 'credit_card'),
        )->assertStatus(200);
        self::assertSame(5, $this->getProductStock($plantId));

        $tok2Res = $this->postJson("/api/v1/orders/{$order1Id}/payment-token", [], $hdrCust1);
        $tok2Res->assertStatus(200);
        $midtransOrderR2 = (string) $this->decodeJsonResponse($tok2Res)['data']['midtrans_order_id'];
        self::assertSame($order1Code . '-R2', $midtransOrderR2);

        // Pelunasan pada attempt -R2 via HTTP Webhook & replay idempoten 2x
        $settlePayload = $this->signedWebhookPayload($midtransOrderR2, '200', '298000.00', 'settlement', 'tx-e2e-paid-1', 'qris');
        $paid1Res      = $this->postJson('/api/v1/webhooks/midtrans', $settlePayload);
        $paid1Res->assertStatus(200);
        self::assertSame('processing', $this->decodeJsonResponse($paid1Res)['data']['status']);
        self::assertSame('paid', $this->decodeJsonResponse($paid1Res)['data']['payment_status']);

        $paidReplayRes = $this->postJson('/api/v1/webhooks/midtrans', $settlePayload);
        $paidReplayRes->assertStatus(200);
        self::assertSame('processing', $this->decodeJsonResponse($paidReplayRes)['data']['status']);

        // Customer 1 menerima notifikasi inbox atas perubahan status pembayaran
        $notifRes = $this->getJson('/api/v1/notifications', $hdrCust1);
        $notifRes->assertStatus(200);
        self::assertGreaterThanOrEqual(1, count($this->decodeJsonResponse($notifRes)['data']));

        // Staff proses pengiriman + input resi -> Customer konfirmasi Pesanan Diterima -> completed
        $shipRes = $this->patchJson("/api/v1/admin/orders/{$order1Id}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'JNE-TMJ-E2E-01',
        ], $hdrStaff);
        $shipRes->assertStatus(200);
        self::assertSame('shipped', $this->decodeJsonResponse($shipRes)['data']['status']);

        $confirmRes = $this->postJson("/api/v1/orders/{$order1Id}/confirm-received", [], $hdrCust1);
        $confirmRes->assertStatus(200);
        $completedOrder1 = $this->decodeJsonResponse($confirmRes)['data'];
        self::assertSame('completed', $completedOrder1['status']);

        // Cari order_item_id untuk Monstera King & kirim ulasan
        $plantOrderItemId = null;
        foreach ($completedOrder1['items'] as $orderItem) {
            if ((int) $orderItem['product_id'] === $plantId) {
                $plantOrderItemId = (int) $orderItem['id'];
                break;
            }
        }
        self::assertNotNull($plantOrderItemId);

        $reviewRes = $this->postJson(
            "/api/v1/orders/{$order1Id}/items/{$plantOrderItemId}/review",
            ['rating' => 4, 'comment' => 'Tanaman dikemas aman dengan pelindung daun!'],
            $hdrCust1,
        );
        $reviewRes->assertStatus(201);
        $reviewId = (int) $this->decodeJsonResponse($reviewRes)['data']['id'];

        $pubDetail = $this->decodeJsonResponse($this->getJson("/api/v1/products/{$plantSlug}"))['data'];
        self::assertEquals(4.0, $pubDetail['rating_avg']);
        self::assertSame(1, $pubDetail['review_count']);

        // Owner sembunyikan lalu tampilkan kembali ulasan
        $this->patchJson("/api/v1/admin/owner/reviews/{$reviewId}/visibility", [
            'is_hidden'     => true,
            'hidden_reason' => 'Verifikasi moderasi ulasan',
        ], $hdrOwner)->assertStatus(200);
        self::assertSame(0, $this->decodeJsonResponse($this->getJson("/api/v1/products/{$plantSlug}"))['data']['review_count']);

        $this->patchJson("/api/v1/admin/owner/reviews/{$reviewId}/visibility", [
            'is_hidden' => false,
        ], $hdrOwner)->assertStatus(200);
        self::assertSame(1, $this->decodeJsonResponse($this->getJson("/api/v1/products/{$plantSlug}"))['data']['review_count']);

        // Staff arsipkan Bibit Calathea Lama (UJ-4 / RULE-12):
        // hilang dari katalog publik, utuh di detail order, masuk skipped_items saat buy-again
        $this->deleteJson("/api/v1/admin/products/{$archivedProdId}", $hdrStaff)->assertStatus(200);
        $pubList      = $this->decodeJsonResponse($this->getJson('/api/v1/products?limit=20'))['data'];
        $pubProdIds   = array_map(static fn (array $p): int => (int) $p['id'], $pubList);
        self::assertNotContains($archivedProdId, $pubProdIds);
        self::assertContains($plantId, $pubProdIds);

        $orderDetailAfterArchive = $this->decodeJsonResponse($this->getJson("/api/v1/orders/{$order1Id}", $hdrCust1))['data'];
        self::assertCount(3, $orderDetailAfterArchive['items']);

        $buyAgainRes = $this->postJson("/api/v1/orders/{$order1Id}/buy-again", [], $hdrCust1);
        $buyAgainRes->assertStatus(200);
        $buyAgainData = $this->decodeJsonResponse($buyAgainRes)['data'];
        self::assertCount(2, $buyAgainData['added_items']);
        self::assertCount(1, $buyAgainData['skipped_items']);
        self::assertSame($archivedProdId, $buyAgainData['skipped_items'][0]['product_id']);

        // =====================================================================
        // FASE D: UJ-2 Beli Sekarang Ambil di Toko (Rp0 Ongkir & Kemasan)
        // =====================================================================
        $reg2 = $this->postJson('/api/v1/auth/register', [
            'name'     => 'Budi Kolektor Dua',
            'email'    => 'budi.dua@example.com',
            'password' => 'BudiAman#2026',
            'phone'    => '081355556666',
        ]);
        $reg2->assertStatus(201);
        $hdrCust2 = [
            'Authorization' => 'Bearer ' . $this->decodeJsonResponse($reg2)['data']['access_token'],
        ];

        $pickupOrderRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'handling_notes'     => 'Ambil siang di kios',
        ], $hdrCust2);
        $pickupOrderRes->assertStatus(201);
        $order2     = $this->decodeJsonResponse($pickupOrderRes)['data'];
        $order2Id   = (int) $order2['id'];
        $order2Code = (string) $order2['order_code'];
        self::assertSame(0, $order2['shipping_cost']);
        self::assertSame(0, $order2['protective_packaging_fee']);
        self::assertSame(150000, $order2['total_amount']);
        self::assertSame(4, $this->getProductStock($plantId));

        $this->postJson(
            '/api/v1/webhooks/midtrans',
            $this->signedWebhookPayload($order2Code, '200', '150000.00', 'settlement', 'tx-e2e-paid-2'),
        )->assertStatus(200);

        $this->patchJson("/api/v1/admin/orders/{$order2Id}/status", ['status' => 'ready_for_pickup'], $hdrStaff)->assertStatus(200);
        $this->patchJson("/api/v1/admin/orders/{$order2Id}/status", ['status' => 'completed'], $hdrStaff)->assertStatus(200);

        // =====================================================================
        // FASE E: UJ-3 Batal Instan, Auto-Cancel 1 Jam, Batal Lunas & Refund,
        //         Pemulihan Kuota Voucher LIMIT1, & Laporan Penjualan Owner (UJ-5)
        // =====================================================================
        // E1. Batal instan saat pending_payment -> stok & kuota LIMIT1 pulih
        $instantCancelOrder = $this->decodeJsonResponse($this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'LIMIT1',
        ], $hdrCust2))['data'];
        self::assertSame(3, $this->getProductStock($plantId));
        self::assertSame(135000, $instantCancelOrder['total_amount']);

        $this->rawJsonRequest('POST', "/api/v1/orders/{$instantCancelOrder['id']}/cancel", '{}', $hdrCust2)->assertStatus(200);
        self::assertSame(4, $this->getProductStock($plantId));
        self::assertSame(0, (int) $this->conn->table('vouchers')->where('id', $limitVoucherId)->get()->getRowArray()['used_count']);

        // E2. Auto-Cancel 1 jam pada order unpaid melewati expires_at -> status expired + stok pulih
        $expiredOrder = $this->decodeJsonResponse($this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
        ], $hdrCust2))['data'];
        self::assertSame(3, $this->getProductStock($plantId));

        $pastUtc = (new DateTimeImmutable('-5 minutes', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $this->conn->table('orders')->where('id', (int) $expiredOrder['id'])->update(['expires_at' => $pastUtc]);
        $autoSummary = Services::orderAutoCancelService()->cancelExpiredOrders(
            100,
            new DateTimeImmutable('now', new DateTimeZone('UTC')),
        );
        self::assertSame(1, $autoSummary['cancelled']);
        self::assertSame(4, $this->getProductStock($plantId));

        // E3. Checkout ulang memakai LIMIT1 (membuktikan kuota pulih), lunas, ajukan batal -> Owner Approve & Refund Completed
        $paidCancelOrder = $this->decodeJsonResponse($this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'voucher_code'       => 'LIMIT1',
        ], $hdrCust2))['data'];
        $paidCancelId   = (int) $paidCancelOrder['id'];
        $paidCancelCode = (string) $paidCancelOrder['order_code'];
        self::assertSame(135000, $paidCancelOrder['total_amount']);
        self::assertSame(3, $this->getProductStock($plantId));

        $this->postJson(
            '/api/v1/webhooks/midtrans',
            $this->signedWebhookPayload($paidCancelCode, '200', '135000.00', 'settlement', 'tx-e2e-paid-cancel'),
        )->assertStatus(200);

        $this->postJson("/api/v1/orders/{$paidCancelId}/cancel", [
            'reason' => 'Ingin ganti varian ukuran lebih besar',
        ], $hdrCust2)->assertStatus(200);

        // Staff ditolak 409 memproses status saat cancel_requested
        $this->patchJson("/api/v1/admin/orders/{$paidCancelId}/status", ['status' => 'ready_for_pickup'], $hdrStaff)->assertStatus(409);

        // Owner menyetujui pembatalan -> stok kembali 4, used_count LIMIT1 kembali 0, refund_status pending
        $approveRes = $this->rawJsonRequest('POST', "/api/v1/admin/owner/cancellations/{$paidCancelId}/approve", '{}', $hdrOwner);
        $approveRes->assertStatus(200);
        self::assertSame('pending', $this->decodeJsonResponse($approveRes)['data']['refund_status']);
        self::assertSame(4, $this->getProductStock($plantId));
        self::assertSame(0, (int) $this->conn->table('vouchers')->where('id', $limitVoucherId)->get()->getRowArray()['used_count']);

        // LIMIT1 kembali valid saat divalidasi Customer 2 untuk checkout berikutnya
        $recheckLimit = $this->postJson('/api/v1/checkout/validate-voucher', [
            'code'     => 'LIMIT1',
            'subtotal' => 150000,
        ], $hdrCust2);
        $recheckLimit->assertStatus(200);
        self::assertTrue($this->decodeJsonResponse($recheckLimit)['data']['valid']);

        // Owner menandai Refund Selesai -> refund_status completed
        $refundRes = $this->patchJson("/api/v1/admin/owner/cancellations/{$paidCancelId}/refund", [
            'refund_status' => 'completed',
        ], $hdrOwner);
        $refundRes->assertStatus(200);
        self::assertSame('completed', $this->decodeJsonResponse($refundRes)['data']['refund_status']);

        // E4. Verifikasi akhir KPI Laporan Ringkas Penjualan Owner (today)
        // Gross paid = 298000 (Order 1) + 150000 (Order 2) + 135000 (Order 3c) = 583000
        // Refund / cancelled paid = 135000 -> Net revenue = 448000
        $reportRes = $this->getJson('/api/v1/admin/owner/reports/sales?period=today', $hdrOwner);
        $reportRes->assertStatus(200);
        $summary = $this->decodeJsonResponse($reportRes)['data']['summary'];
        self::assertSame(583000, $summary['total_gross_revenue']);
        self::assertSame(135000, $summary['refunded_or_cancelled_amount']);
        self::assertSame(135000, $summary['completed_refund_amount']);
        self::assertSame(448000, $summary['total_net_revenue']);
        self::assertSame(2, $summary['net_orders_count']);
        self::assertSame(2, $summary['completed_orders_count']);
        self::assertSame(1, $summary['cancelled_or_refunded_orders_count']);
    }

    private function getProductStock(int $productId): int
    {
        $row = $this->conn->table('products')->where('id', $productId)->get()->getRowArray();

        return (int) ($row['stock'] ?? -1);
    }

    /**
     * @param array<string, string> $headers
     */
    private function rawJsonRequest(string $method, string $path, string $rawBody, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody($rawBody)
            ->call($method, $path);
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    private function patchJson(string $path, array $payload, array $headers = []): TestResponse
    {
        $rawBody = $payload === [] ? '{}' : json_encode($payload, JSON_THROW_ON_ERROR);

        return $this->rawJsonRequest('PATCH', $path, $rawBody, $headers);
    }

    /**
     * @param array<string, string> $headers
     */
    private function deleteJson(string $path, array $headers = []): TestResponse
    {
        return $this->withHeaders(array_merge(['Accept' => 'application/json'], $headers))
            ->withBody('')
            ->call('DELETE', $path);
    }

    /**
     * @return array<string, mixed>
     */
    private function signedWebhookPayload(
        string $orderId,
        string $statusCode,
        string $grossAmount,
        string $txStatus,
        string $txId,
        string $paymentType = 'qris',
    ): array {
        return [
            'order_id'           => $orderId,
            'status_code'        => $statusCode,
            'gross_amount'       => $grossAmount,
            'signature_key'      => hash('sha512', $orderId . $statusCode . $grossAmount . self::WEBHOOK_SERVER_KEY),
            'transaction_status' => $txStatus,
            'transaction_id'     => $txId,
            'payment_type'       => $paymentType,
            'fraud_status'       => 'accept',
        ];
    }

    private function resetSharedServices(): void
    {
        foreach ([
            'regionService',
            'addressService',
            'shippingRateService',
            'cartService',
            'voucherService',
            'checkoutService',
            'orderPaymentService',
            'midtransWebhookService',
            'orderAutoCancelService',
            'orderTrackingService',
            'adminOrderService',
            'orderCancellationService',
            'reviewService',
            'notificationService',
            'ownerSalesReportService',
            'adminCatalogService',
            'storefrontCatalogService',
        ] as $serviceName) {
            Services::resetSingle($serviceName);
        }
    }
}
