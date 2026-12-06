<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeMidtransGateway;
use Tests\Support\FakeShippingRateGateway;

final class OrderPaymentApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeMidtransGateway $fakeMidtrans;
    private FakeShippingRateGateway $fakeShipping;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();

        $this->fakeMidtrans = new FakeMidtransGateway();
        $this->fakeShipping = new FakeShippingRateGateway();

        Services::injectMock('midtransGateway', $this->fakeMidtrans);
        Services::injectMock('shippingRateGateway', $this->fakeShipping);
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('midtransGateway');
        Services::resetSingle('shippingRateGateway');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testOrderPaymentEndpointsRejectGuest401StaffOwner403AndOtherCustomer404(): void
    {
        $this->getJson('/api/v1/orders/1')->assertStatus(401);
        $this->postJson('/api/v1/orders/1/payment-token', [])->assertStatus(401);
        $this->postJson('/api/v1/orders/1/payment-status/sync', [])->assertStatus(401);

        foreach (['staff', 'owner'] as $role) {
            $admin = $this->createUserFixture(['role' => $role]);
            $hdr   = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($admin)];

            $this->getJson('/api/v1/orders/1', $hdr)->assertStatus(403);
            $this->postJson('/api/v1/orders/1/payment-token', [], $hdr)->assertStatus(403);
            $this->postJson('/api/v1/orders/1/payment-status/sync', [], $hdr)->assertStatus(403);
        }

        $ownerCustomer = $this->createUserFixture(['role' => 'customer', 'phone' => null]);
        $otherCustomer = $this->createUserFixture(['role' => 'customer']);
        $hdrOwner      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($ownerCustomer)];
        $hdrOther      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($otherCustomer)];

        $plantId = $this->seedProduct('Monstera Adansonii Variegata', 120000, 5, 600, 1);
        $order   = $this->createBuyNowPickupOrder($hdrOwner, $plantId, 1);
        $orderId = (int) $order['id'];

        $this->getJson("/api/v1/orders/{$orderId}", $hdrOther)->assertStatus(404);
        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdrOther)->assertStatus(404);
        $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdrOther)->assertStatus(404);
    }

    public function testCreateSnapTokenTruncatesLongItemNamesOmitsEmptyPhoneAndReusesIdempotently(): void
    {
        $this->seedStoreSettings(201, 5000);
        $customer = $this->createUserFixture([
            'role'  => 'customer',
            'name'  => 'Siti Florikultura',
            'email' => 'siti.flora@example.com',
            'phone' => null,
        ]);
        $hdr       = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $addressId = $this->seedUserAddress((int) $customer['id'], 305, '', "Nabila\n🌸 Kebun");

        $longName = 'Aglaonema Red Sumatra Koleksi Premium Jumbo Daun Rimbun Siap Pajang';
        $plantId  = $this->seedProduct($longName, 95000, 4, 700, 1);

        $checkoutRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 2,
            'fulfillment_method' => 'expedition',
            'address_id'         => $addressId,
            'courier_code'       => 'jne',
            'courier_service'    => 'REG',
        ], $hdr);
        $checkoutRes->assertStatus(201);
        $order     = $this->decodeJsonResponse($checkoutRes)['data'];
        $orderId   = (int) $order['id'];
        $orderCode = (string) $order['order_code'];

        // Terbitkan token perdana
        $tokenRes1 = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $tokenRes1->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower((string) $tokenRes1->response()->getHeaderLine('Cache-Control')));

        $body1 = $this->decodeJsonResponse($tokenRes1);
        $this->assertFalse($body1['meta']['reused']);
        $this->assertSame($orderCode, $body1['meta']['midtrans_order_id']);
        $this->assertSame(1, $body1['meta']['payment_attempt']);
        $this->assertNotEmpty($body1['data']['snap_token']);
        $this->assertNotEmpty($body1['data']['snap_redirect_url']);
        $this->assertCount(1, $this->fakeMidtrans->snapCalls);

        // Verifikasi payload ke Midtrans: item_details sum === total_amount, nama <= 50 char, expiry UTC, phone dihilangkan jika kosong
        $sent = $this->fakeMidtrans->snapCalls[0];
        $this->assertSame($orderCode, $sent['transaction_details']['order_id']);
        $this->assertSame((int) $order['total_amount'], (int) $sent['transaction_details']['gross_amount']);
        $this->assertArrayNotHasKey('phone', $sent['customer_details']);
        $this->assertSame('minute', $sent['expiry']['unit']);
        $this->assertGreaterThanOrEqual(59, $sent['expiry']['duration']);
        $this->assertLessThanOrEqual(60, $sent['expiry']['duration']);
        $this->assertStringEndsWith('+0000', (string) $sent['expiry']['start_time']);

        $itemSum = 0;
        foreach ($sent['item_details'] as $item) {
            $this->assertLessThanOrEqual(50, mb_strlen((string) $item['name']));
            $itemSum += (int) $item['price'] * (int) $item['quantity'];
        }
        $this->assertSame((int) $order['total_amount'], $itemSum);

        // Panggilan kedua bersifat idempoten (mengembalikan token tersimpan tanpa memanggil Snap lagi)
        $tokenRes2 = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $tokenRes2->assertStatus(200);
        $body2 = $this->decodeJsonResponse($tokenRes2);
        $this->assertTrue($body2['meta']['reused']);
        $this->assertSame($body1['data']['snap_token'], $body2['data']['snap_token']);
        $this->assertCount(1, $this->fakeMidtrans->snapCalls);
    }

    public function testDenyAllowsChangeMethodRetryAttemptAndPreservesStockUntilExpiry(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Philodendron Pink Princess', 150000, 3, 500, 1);

        $order     = $this->createBuyNowPickupOrder($hdr, $plantId, 2);
        $orderId   = (int) $order['id'];
        $orderCode = (string) $order['order_code'];

        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr)->assertStatus(200);

        // Gateway mengembalikan status deny
        $this->fakeMidtrans->statusResponsesByOrderId[$orderCode] = [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-deny-1',
            'transaction_status' => 'deny',
            'payment_type'       => 'credit_card',
            'fraud_status'       => 'deny',
        ];

        $syncRes = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $syncRes->assertStatus(200);
        $syncData = $this->decodeJsonResponse($syncRes);
        $this->assertTrue($syncData['meta']['gateway_synced']);
        $this->assertSame('pending_payment', $syncData['data']['status']);
        $this->assertSame('failed', $syncData['data']['payment_status']);

        // Stok tetap terkunci selama belum melewati 1 jam
        $productRow = $this->db->table('products')->where('id', $plantId)->get()->getRowArray();
        $this->assertSame(1, (int) $productRow['stock']);

        // Customer menekan Ubah Metode -> membuat attempt baru -R2 dengan snap_token baru & reset unpaid
        $retryRes = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $retryRes->assertStatus(200);
        $retryBody = $this->decodeJsonResponse($retryRes);
        $this->assertFalse($retryBody['meta']['reused']);
        $this->assertSame($orderCode . '-R2', $retryBody['meta']['midtrans_order_id']);
        $this->assertSame(2, $retryBody['meta']['payment_attempt']);
        $this->assertSame('unpaid', $retryBody['data']['payment_status']);

        // Attempt ke-2 lunas (settlement) -> sync membaca midtrans_order_id aktif (-R2)
        $this->fakeMidtrans->statusResponsesByOrderId[$orderCode . '-R2'] = [
            'order_id'           => $orderCode . '-R2',
            'transaction_id'     => 'tx-settle-2',
            'transaction_status' => 'settlement',
            'payment_type'       => 'qris',
            'fraud_status'       => 'accept',
        ];

        $paidRes = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $paidRes->assertStatus(200);
        $paidData = $this->decodeJsonResponse($paidRes)['data'];
        $this->assertSame('processing', $paidData['status']);
        $this->assertSame('paid', $paidData['payment_status']);
        $this->assertSame('qris', $paidData['payment_type']);
        $this->assertNotNull($paidData['paid_at']);

        // Monotonic State Guard: respons expire/404 sesudah lunas tidak menurunkan status & tidak restore stok
        $this->fakeMidtrans->statusResponsesByOrderId[$orderCode . '-R2'] = [
            'order_id'           => $orderCode . '-R2',
            'transaction_id'     => 'tx-stale-exp',
            'transaction_status' => 'expire',
            'payment_type'       => 'qris',
        ];
        $guardRes = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $guardRes->assertStatus(200);
        $guardData = $this->decodeJsonResponse($guardRes)['data'];
        $this->assertSame('processing', $guardData['status']);
        $this->assertSame('paid', $guardData['payment_status']);

        $productAfter = $this->db->table('products')->where('id', $plantId)->get()->getRowArray();
        $this->assertSame(1, (int) $productAfter['stock']);
    }

    public function testLazyExpiryRecoveryAndIdempotentStockRestoreOnExpire(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Calathea Orbifolia', 75000, 6, 400, 1);

        $order   = $this->createBuyNowPickupOrder($hdr, $plantId, 2);
        $orderId = (int) $order['id'];

        // Stok berkurang dari 6 menjadi 4 saat checkout
        $this->assertSame(4, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Simulasikan batas 1 jam lewat
        $expiredAt = (new DateTimeImmutable('-2 minutes', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $this->db->table('orders')->where('id', $orderId)->update(['expires_at' => $expiredAt]);

        // GET /orders/{id} otomatis melakukan lazy expiry recovery dan memulihkan stok 1x
        $showRes = $this->getJson("/api/v1/orders/{$orderId}", $hdr);
        $showRes->assertStatus(200);
        $showData = $this->decodeJsonResponse($showRes)['data'];
        $this->assertSame('cancelled', $showData['status']);
        $this->assertSame('expired', $showData['payment_status']);
        $this->assertNotNull($showData['cancelled_at']);
        $this->assertSame(6, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Panggilan ulang payment-token setelah expired ditolak 409 ORDER_PAYMENT_EXPIRED & stok tidak dobel
        $tokRes = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $tokRes->assertStatus(409);
        $this->assertSame('ORDER_PAYMENT_EXPIRED', $this->decodeJsonResponse($tokRes)['code']);
        $this->assertSame(6, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);
    }

    public function testSyncHandles404SafelyExpireRestoresStockOnceAndLatePaymentMarksRefundPending(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Caladium Red Star', 45000, 5, 300, 1);

        $order     = $this->createBuyNowPickupOrder($hdr, $plantId, 2);
        $orderId   = (int) $order['id'];
        $orderCode = (string) $order['order_code'];

        // Midtrans 404 (user baru buka Snap, belum pilih metode) -> aman 200 dengan gateway_synced=false
        $this->fakeMidtrans->statusDefaultHttpCode = 404;
        $pending404Res                             = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $pending404Res->assertStatus(200);
        $pending404Body = $this->decodeJsonResponse($pending404Res);
        $this->assertFalse($pending404Body['meta']['gateway_synced']);
        $this->assertSame('pending_payment', $pending404Body['data']['status']);

        // Midtrans mengembalikan expire -> cancelled + stok kembali 5
        $this->fakeMidtrans->statusResponsesByOrderId[$orderCode] = [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-exp-1',
            'transaction_status' => 'expire',
            'payment_type'       => 'bank_transfer',
        ];
        $expRes = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $expRes->assertStatus(200);
        $expData = $this->decodeJsonResponse($expRes)['data'];
        $this->assertSame('cancelled', $expData['status']);
        $this->assertSame('expired', $expData['payment_status']);
        $this->assertSame(5, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Late payment (settlement masuk setelah order terlanjur cancelled & stok dipulihkan) -> tetap cancelled + refund_status='pending'
        $this->fakeMidtrans->statusResponsesByOrderId[$orderCode] = [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-late-settle',
            'transaction_status' => 'settlement',
            'payment_type'       => 'bank_transfer',
        ];
        $lateRes = $this->postJson("/api/v1/orders/{$orderId}/payment-status/sync", [], $hdr);
        $lateRes->assertStatus(200);
        $lateData = $this->decodeJsonResponse($lateRes)['data'];
        $this->assertSame('cancelled', $lateData['status']);
        $this->assertSame('paid', $lateData['payment_status']);
        $this->assertSame('pending', $lateData['refund_status']);
        $this->assertSame(5, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);
    }

    public function testSettlementFraudDenyChallengeCancelRefundAndOldAttemptRefundGuard(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Anthurium Clarinervium', 200000, 5, 600, 1);

        $order     = $this->createBuyNowPickupOrder($hdr, $plantId, 1);
        $orderId   = (int) $order['id'];
        $orderCode = (string) $order['order_code'];

        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr)->assertStatus(200);

        // D2: settlement + fraud_status=challenge tetap pending_payment/unpaid
        $service = Services::orderPaymentService();
        $chal    = $service->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-chal',
            'transaction_status' => 'settlement',
            'fraud_status'       => 'challenge',
            'payment_type'       => 'credit_card',
        ]);
        $this->assertSame('pending_payment', $chal['status']);
        $this->assertSame('unpaid', $chal['payment_status']);

        // D2: settlement + fraud_status=deny masuk failed (bukan paid!)
        $denied = $service->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-deny-fraud',
            'transaction_status' => 'settlement',
            'fraud_status'       => 'deny',
            'payment_type'       => 'credit_card',
        ]);
        $this->assertSame('pending_payment', $denied['status']);
        $this->assertSame('failed', $denied['payment_status']);

        // Customer tekan Ubah Metode -> attempt 2 (-R2)
        $retryRes = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $retryRes->assertStatus(200);
        $this->assertSame($orderCode . '-R2', $this->decodeJsonResponse($retryRes)['meta']['midtrans_order_id']);

        // D3: Attempt 1 ($orderCode) ternyata terlambat settlement -> update midtrans_order_id ke $orderCode
        $paidOldAttempt = $service->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-old-settle',
            'transaction_status' => 'settlement',
            'fraud_status'       => 'accept',
            'payment_type'       => 'qris',
        ]);
        $this->assertSame('processing', $paidOldAttempt['status']);
        $this->assertSame('paid', $paidOldAttempt['payment_status']);
        $this->assertSame($orderCode, $paidOldAttempt['midtrans_order_id']);

        // D3: Webhook refund untuk order_id attempt tersebut memperbarui refund_status=completed tanpa memulihkan stok lagi
        $refunded = $service->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode,
            'transaction_id'     => 'tx-old-settle',
            'transaction_status' => 'refund',
            'payment_type'       => 'qris',
        ]);
        $this->assertSame('completed', $refunded['refund_status']);
        $this->assertSame(4, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Skenario cancel memulihkan stok 1x
        $order2     = $this->createBuyNowPickupOrder($hdr, $plantId, 2);
        $order2Id   = (int) $order2['id'];
        $order2Code = (string) $order2['order_code'];
        $cancelled  = $service->applyGatewayTransactionStatus($order2Id, [
            'order_id'           => $order2Code,
            'transaction_id'     => 'tx-cancel-2',
            'transaction_status' => 'cancel',
            'payment_type'       => 'bank_transfer',
        ]);
        $this->assertSame('cancelled', $cancelled['status']);
        $this->assertSame('cancelled', $cancelled['payment_status']);
        $this->assertSame(4, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);
    }

    public function testSnapPayloadSanitizesEmojiFallbackPhoneAndIncludesDiscountItem(): void
    {
        $customer = $this->createUserFixture([
            'role'  => 'customer',
            'name'  => "Nabila\n🌸 Kebun",
            'email' => 'nabila@example.com',
            'phone' => '081999888777',
        ]);
        $hdr       = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $this->seedStoreSettings(201, 5000);
        $addressId = $this->seedUserAddress((int) $customer['id'], 305, '', "Nabila\n🌸 Kebun");
        $plantId   = $this->seedProduct("Monstera 🌱 King   Edition\tSuper", 100000, 4, 500, 1);

        $checkoutRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'expedition',
            'address_id'         => $addressId,
            'courier_code'       => 'jne',
            'courier_service'    => 'REG',
        ], $hdr);
        $checkoutRes->assertStatus(201);
        $orderId = (int) $this->decodeJsonResponse($checkoutRes)['data']['id'];

        // Simulasikan order punya diskon voucher
        $row = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        $this->db->table('orders')->where('id', $orderId)->update([
            'voucher_code'    => 'MEKAR10',
            'discount_amount' => 10000,
            'total_amount'    => (int) $row['total_amount'] - 10000,
        ]);

        $tokenRes = $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr);
        $tokenRes->assertStatus(200);

        $sent = $this->fakeMidtrans->snapCalls[0];
        $this->assertSame('Nabila Kebun', $sent['customer_details']['first_name']);
        $this->assertSame('081999888777', $sent['customer_details']['phone']);
        $this->assertSame('Monstera King Edition Super', $sent['item_details'][0]['name']);

        $discountItems = array_values(array_filter(
            $sent['item_details'],
            static fn (array $item): bool => ($item['id'] ?? '') === 'DISCOUNT',
        ));
        $this->assertCount(1, $discountItems);
        $this->assertSame(-10000, $discountItems[0]['price']);

        $sum = 0;
        foreach ($sent['item_details'] as $item) {
            $sum += (int) $item['price'] * (int) $item['quantity'];
        }
        $this->assertSame((int) $sent['transaction_details']['gross_amount'], $sum);
    }

    /**
     * @param array<string, string> $headers
     *
     * @return array<string, mixed>
     */
    private function createBuyNowPickupOrder(array $headers, int $productId, int $qty): array
    {
        $res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $productId,
            'quantity'           => $qty,
            'fulfillment_method' => 'pickup',
        ], $headers);
        $res->assertStatus(201);

        return $this->decodeJsonResponse($res)['data'];
    }

    private function seedProduct(
        string $name,
        int $price,
        int $stock,
        int $weightGrams,
        int $needsProtective,
    ): int {
        $now = gmdate('Y-m-d H:i:s');
        $cat = $this->db->table('categories')->limit(1)->get()->getRowArray();
        if ($cat === null) {
            $this->db->table('categories')->insert([
                'name'       => 'Tanaman Hias',
                'slug'       => 'tanaman-hias-' . bin2hex(random_bytes(3)),
                'is_active'  => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
            $catId = (int) $this->db->insertID();
        } else {
            $catId = (int) $cat['id'];
        }

        $this->db->table('products')->insert([
            'category_id'             => $catId,
            'name'                    => $name,
            'slug'                    => 'prod-' . bin2hex(random_bytes(5)),
            'description'             => 'Deskripsi ' . $name,
            'price'                   => $price,
            'stock'                   => $stock,
            'weight_grams'            => $weightGrams,
            'butuh_kemasan_protektif' => $needsProtective,
            'is_active'               => 1,
            'created_at'              => $now,
            'updated_at'              => $now,
        ]);

        return (int) $this->db->insertID();
    }

    private function seedStoreSettings(int $originSubdistrictId, int $protectiveFee): void
    {
        $now = gmdate('Y-m-d H:i:s');
        $row = $this->db->table('store_settings')->where('id', 1)->get()->getRowArray();
        if ($row === null) {
            $this->db->table('store_settings')->insert([
                'id'                       => 1,
                'store_name'               => 'Tunas Mekar Jaya',
                'origin_province_id'       => 10,
                'origin_city_id'           => 101,
                'origin_subdistrict_id'    => $originSubdistrictId,
                'origin_label'             => 'Cilacap Tengah, Cilacap',
                'protective_packaging_fee' => $protectiveFee,
                'whatsapp_number'          => '6281234567890',
                'store_address'            => 'Jl. Kebon Raya No. 5, Cilacap',
                'created_at'               => $now,
                'updated_at'               => $now,
            ]);
        } else {
            $this->db->table('store_settings')->where('id', 1)->update([
                'origin_subdistrict_id'    => $originSubdistrictId,
                'protective_packaging_fee' => $protectiveFee,
                'updated_at'               => $now,
            ]);
        }
    }

    private function seedUserAddress(int $userId, int $subdistrictId, string $phone, string $recipientName = 'Siti Florikultura'): int
    {
        $now = gmdate('Y-m-d H:i:s');
        $this->db->table('user_addresses')->insert([
            'user_id'          => $userId,
            'label'            => 'Rumah',
            'recipient_name'   => $recipientName,
            'recipient_phone'  => $phone,
            'province_id'      => 10,
            'province_name'    => 'Jawa Tengah',
            'city_id'          => 105,
            'city_name'        => 'Banyumas',
            'subdistrict_id'   => $subdistrictId,
            'subdistrict_name' => 'Purwokerto Utara',
            'postal_code'      => '53122',
            'full_address'     => 'Jl. HR Bunyamin No. 12',
            'is_default'       => 1,
            'created_at'       => $now,
            'updated_at'       => $now,
        ]);

        return (int) $this->db->insertID();
    }
}
