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

final class CustomerAndAdminOrdersApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeShippingRateGateway $fakeShipping;
    private FakeMidtransGateway $fakeMidtrans;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();

        $this->fakeShipping = new FakeShippingRateGateway();
        $this->fakeMidtrans = new FakeMidtransGateway();

        Services::injectMock('shippingRateGateway', $this->fakeShipping);
        Services::injectMock('midtransGateway', $this->fakeMidtrans);
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('orderAutoCancelService');
        Services::resetSingle('cartService');
        Services::resetSingle('orderTrackingService');
        Services::resetSingle('adminOrderService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('shippingRateGateway');
        Services::resetSingle('midtransGateway');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('orderAutoCancelService');
        Services::resetSingle('cartService');
        Services::resetSingle('orderTrackingService');
        Services::resetSingle('adminOrderService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testOrderTrackingAndAdminOrderEndpointsEnforceStrictRbacAndAntiIdor(): void
    {
        $this->getJson('/api/v1/orders')->assertStatus(401);
        $this->postJson('/api/v1/orders/1/confirm-received', [])->assertStatus(401);
        $this->postJson('/api/v1/orders/1/buy-again', [])->assertStatus(401);
        $this->getJson('/api/v1/admin/orders')->assertStatus(401);
        $this->getJson('/api/v1/admin/orders/1')->assertStatus(401);
        $this->patchJson('/api/v1/admin/orders/1/status', ['status' => 'shipped'])->assertStatus(401);

        $custA = $this->createUserFixture(['role' => 'customer']);
        $custB = $this->createUserFixture(['role' => 'customer']);
        $staff = $this->createUserFixture(['role' => 'staff']);
        $owner = $this->createUserFixture(['role' => 'owner']);

        $hdrA     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($custA)];
        $hdrB     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($custB)];
        $hdrStaff = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $hdrOwner = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // Customer ditolak 403 di seluruh endpoint Admin Orders
        $this->getJson('/api/v1/admin/orders', $hdrA)->assertStatus(403);
        $this->getJson('/api/v1/admin/orders/1', $hdrA)->assertStatus(403);
        $this->patchJson('/api/v1/admin/orders/1/status', ['status' => 'ready_for_pickup'], $hdrA)->assertStatus(403);

        // Staff & Owner ditolak 403 di endpoint Customer Orders
        foreach ([$hdrStaff, $hdrOwner] as $adminHdr) {
            $this->getJson('/api/v1/orders', $adminHdr)->assertStatus(403);
            $this->postJson('/api/v1/orders/1/confirm-received', [], $adminHdr)->assertStatus(403);
            $this->postJson('/api/v1/orders/1/buy-again', [], $adminHdr)->assertStatus(403);
        }

        // Anti-IDOR Customer B tidak bisa akses/mutasi order milik Customer A
        $plantId = $this->seedProduct('Monstera Adansonii', 85000, 5, 400, 1);
        $orderA  = $this->createPickupOrder($hdrA, $plantId, 1);
        $orderId = (int) $orderA['id'];

        $this->postJson("/api/v1/orders/{$orderId}/confirm-received", [], $hdrB)->assertStatus(404);
        $this->postJson("/api/v1/orders/{$orderId}/buy-again", [], $hdrB)->assertStatus(404);
    }

    public function testCustomerOrdersTabsLazyExpiryLikeEscapeAndPaginationAreConsistent(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $p1 = $this->seedProduct('Calathea Lutea Jumbo', 120000, 10, 800, 1);
        $p2 = $this->seedProduct('Pupuk Organik 100% Asli', 45000, 10, 1000, 0);

        $oExpired = $this->createPickupOrder($hdr, $p1, 2); // akan expired sebelum query
        $oPaid    = $this->createPickupOrder($hdr, $p2, 1);
        $this->markOrderPaid((int) $oPaid['id']);

        // Simulasikan oExpired sudah melewati 1 jam
        $expiredSql = (new DateTimeImmutable('-5 minutes', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $this->db->table('orders')->where('id', $oExpired['id'])->update(['expires_at' => $expiredSql]);

        // Tab unpaid: lazy expiry berjalan SEBELUM COUNT(*)/SELECT -> total harus 0 & stok p1 kembali 10!
        $unpaidRes = $this->getJson('/api/v1/orders?tab=unpaid', $hdr);
        $unpaidRes->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($unpaidRes->response()->getHeaderLine('Cache-Control')));
        $unpaidBody = $this->decodeJsonResponse($unpaidRes);
        $this->assertSame(0, $unpaidBody['meta']['total']);
        $this->assertCount(0, $unpaidBody['data']);
        $this->assertSame(10, (int) $this->db->table('products')->where('id', $p1)->get()->getRowArray()['stock']);

        // Tab cancelled: oExpired otomatis muncul di tab cancelled dengan total = 1!
        $cancelledRes = $this->getJson('/api/v1/orders?tab=cancelled', $hdr);
        $cancelledRes->assertStatus(200);
        $cancelledBody = $this->decodeJsonResponse($cancelledRes);
        $this->assertSame(1, $cancelledBody['meta']['total']);
        $this->assertSame((int) $oExpired['id'], $cancelledBody['data'][0]['id']);

        // Escape SQL LIKE wildcard '%': hanya cocok dengan produk bernama mengandung '%' (Pupuk 100%), bukan Calathea
        $likeRes = $this->getJson('/api/v1/orders?q=' . rawurlencode('100%'), $hdr);
        $likeRes->assertStatus(200);
        $likeBody = $this->decodeJsonResponse($likeRes);
        $this->assertSame(1, $likeBody['meta']['total']);
        $this->assertSame((int) $oPaid['id'], $likeBody['data'][0]['id']);

        // Tab invalid ditolak 422
        $this->getJson('/api/v1/orders?tab=invalid_tab', $hdr)->assertStatus(422);
    }

    public function testAdminAndCustomerOrderLifecycleTrackingNumberValidationAndCancelGuard(): void
    {
        $this->seedStoreSettings(201, 5000);
        $customer = $this->createUserFixture(['role' => 'customer', 'name' => 'Ani Pembeli']);
        $staff    = $this->createUserFixture(['role' => 'staff']);
        $hdrCust  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $hdrStaff = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $addrId   = $this->seedUserAddress((int) $customer['id'], 305);

        $plantId  = $this->seedProduct('Aglaonema Pictum', 200000, 5, 500, 1);
        $expOrder = $this->createExpeditionOrder($hdrCust, $plantId, 1, $addrId);
        $pickOrder = $this->createPickupOrder($hdrCust, $plantId, 1);
        $expId    = (int) $expOrder['id'];
        $pickId   = (int) $pickOrder['id'];

        // Masih unpaid tidak bisa di-ship oleh Admin -> 409
        $this->patchJson("/api/v1/admin/orders/{$expId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'JNE-001122',
        ], $hdrStaff)->assertStatus(409);

        $this->markOrderPaid($expId);
        $this->markOrderPaid($pickId);

        // Staff melihat list admin orders dengan customer summary + detail
        $adminListRes = $this->getJson('/api/v1/admin/orders?tab=processing&q=' . rawurlencode('Ani'), $hdrStaff);
        $adminListRes->assertStatus(200);
        $adminListBody = $this->decodeJsonResponse($adminListRes);
        $this->assertSame(2, $adminListBody['meta']['total']);
        $this->assertSame('Ani Pembeli', $adminListBody['data'][0]['customer']['name']);

        // 1. Expedition: shipped tanpa tracking_number ditolak 422
        $this->patchJson("/api/v1/admin/orders/{$expId}/status", [
            'status' => 'shipped',
        ], $hdrStaff)->assertStatus(422);

        // 2. Expedition: ready_for_pickup ditolak 409; shipped dengan tracking_number valid -> 200
        $this->patchJson("/api/v1/admin/orders/{$expId}/status", [
            'status' => 'ready_for_pickup',
        ], $hdrStaff)->assertStatus(409);

        $shipRes = $this->patchJson("/api/v1/admin/orders/{$expId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'JP-99887766',
        ], $hdrStaff);
        $shipRes->assertStatus(200);
        $shipData = $this->decodeJsonResponse($shipRes)['data'];
        $this->assertSame('shipped', $shipData['status']);
        $this->assertSame('JP-99887766', $shipData['tracking_number']);
        $this->assertNotNull($shipData['shipped_at']);

        // Tidak boleh ubah resi lagi setelah shipped -> 409 INVALID_ORDER_STATUS_TRANSITION
        $this->patchJson("/api/v1/admin/orders/{$expId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'JP-NEW-RESI',
        ], $hdrStaff)->assertStatus(409);

        // 3. Pickup: mengirim tracking_number pada ready_for_pickup ditolak 422!
        $this->patchJson("/api/v1/admin/orders/{$pickId}/status", [
            'status'          => 'ready_for_pickup',
            'tracking_number' => 'RESI-NYASAR',
        ], $hdrStaff)->assertStatus(422);

        $readyRes = $this->patchJson("/api/v1/admin/orders/{$pickId}/status", [
            'status' => 'ready_for_pickup',
        ], $hdrStaff);
        $readyRes->assertStatus(200);
        $this->assertSame('ready_for_pickup', $this->decodeJsonResponse($readyRes)['data']['status']);

        // Tab in_delivery memuat shipped + ready_for_pickup
        $inDelivRes = $this->getJson('/api/v1/orders?tab=in_delivery', $hdrCust);
        $inDelivRes->assertStatus(200);
        $this->assertSame(2, $this->decodeJsonResponse($inDelivRes)['meta']['total']);

        // Customer konfirmasi Pesanan Diterima pada expedition -> completed
        $recvRes = $this->postJson("/api/v1/orders/{$expId}/confirm-received", [], $hdrCust);
        $recvRes->assertStatus(200);
        $recvData = $this->decodeJsonResponse($recvRes)['data'];
        $this->assertSame('completed', $recvData['status']);
        $this->assertNotNull($recvData['completed_at']);

        // Panggilan ulang confirm-received ditolak 409 INVALID_ORDER_STATUS_TRANSITION
        $this->postJson("/api/v1/orders/{$expId}/confirm-received", [], $hdrCust)->assertStatus(409);

        // Admin menyelesaikan pickup -> completed
        $completePickRes = $this->patchJson("/api/v1/admin/orders/{$pickId}/status", [
            'status' => 'completed',
        ], $hdrStaff);
        $completePickRes->assertStatus(200);
        $this->assertSame('completed', $this->decodeJsonResponse($completePickRes)['data']['status']);

        // Guard cancel_requested: Admin tidak bisa memproses order cancel_requested via PATCH status
        $this->db->table('orders')->where('id', $pickId)->update(['status' => 'cancel_requested']);
        $blockedRes = $this->patchJson("/api/v1/admin/orders/{$pickId}/status", [
            'status' => 'completed',
        ], $hdrStaff);
        $blockedRes->assertStatus(409);
        $this->assertSame('ORDER_CANCELLATION_PENDING', $this->decodeJsonResponse($blockedRes)['code']);
    }

    public function testBuyAgainRespectsSoftDeletesStockCapsAndReturns409WhenNothingAvailable(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $pActive   = $this->seedProduct('Philodendron Gloriosum', 90000, 3, 500, 1);
        $pArchived = $this->seedProduct('Alocasia Dragon Scale', 110000, 5, 400, 1);

        // Checkout keranjang berisi 2 item
        $this->postJson('/api/v1/cart/items', ['product_id' => $pActive, 'quantity' => 2], $hdr)->assertStatus(201);
        $this->postJson('/api/v1/cart/items', ['product_id' => $pArchived, 'quantity' => 1], $hdr)->assertStatus(201);
        $cartRows = $this->decodeJsonResponse($this->getJson('/api/v1/cart', $hdr))['data']['items'];
        $cartIds  = array_map(static fn (array $r): int => (int) $r['id'], $cartRows);

        $orderRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'cart',
            'cart_item_ids'      => $cartIds,
            'fulfillment_method' => 'pickup',
        ], $hdr);
        $orderRes->assertStatus(201);
        $orderId = (int) $this->decodeJsonResponse($orderRes)['data']['id'];

        // Order belum selesai tidak bisa Beli Lagi -> 409 ORDER_NOT_COMPLETED
        $this->postJson("/api/v1/orders/{$orderId}/buy-again", [], $hdr)->assertStatus(409);

        // Selesaikan order + Soft-delete pArchived + isi keranjang pActive sudah 2 dari stok 1 (sisa stok 1 saat ini!)
        $this->db->table('orders')->where('id', $orderId)->update([
            'status'         => 'completed',
            'payment_status' => 'paid',
            'completed_at'   => gmdate('Y-m-d H:i:s'),
        ]);
        $this->db->table('products')->where('id', $pArchived)->update([
            'deleted_at' => gmdate('Y-m-d H:i:s'),
            'is_active'  => 0,
        ]);
        // Saat ini stok pActive = 1 (3 - 2); naikkan stok ke 2 lalu masukkan 1 unit di cart sebelumnya -> sisa kapasitas 1
        $this->db->table('products')->where('id', $pActive)->update(['stock' => 2]);
        $this->postJson('/api/v1/cart/items', ['product_id' => $pActive, 'quantity' => 1], $hdr)->assertStatus(201);

        // Beli Lagi -> pActive bertambah 1 (total 2 == stock 2, tidak oversell!), pArchived masuk skipped_items
        $buyAgainRes = $this->postJson("/api/v1/orders/{$orderId}/buy-again", [], $hdr);
        $buyAgainRes->assertStatus(200);
        $buyAgainBody = $this->decodeJsonResponse($buyAgainRes)['data'];
        $this->assertCount(1, $buyAgainBody['added_items']);
        $this->assertSame(1, $buyAgainBody['added_items'][0]['quantity_added']);
        $this->assertCount(1, $buyAgainBody['skipped_items']);
        $this->assertSame($pArchived, $buyAgainBody['skipped_items'][0]['product_id']);
        $this->assertSame(2, $buyAgainBody['cart']['total_quantity']);

        // Panggil Beli Lagi lagi saat keranjang pActive sudah penuh mencapai stok (remainingCapacity == 0) -> 409 BUY_AGAIN_UNAVAILABLE (C1)
        $fullRes = $this->postJson("/api/v1/orders/{$orderId}/buy-again", [], $hdr);
        $fullRes->assertStatus(409);
        $fullBody = $this->decodeJsonResponse($fullRes);
        $this->assertSame('BUY_AGAIN_UNAVAILABLE', $fullBody['code']);
        $this->assertIsArray($fullBody['errors']);
    }

    public function testAdminOrderDetailLazyExpiryOwnerAccessValidationAndBuyAgainEdgeCases(): void
    {
        $this->seedStoreSettings(201, 5000);
        $customer = $this->createUserFixture(['role' => 'customer', 'name' => 'Budi Kolektor']);
        $owner    = $this->createUserFixture(['role' => 'owner']);
        $hdrCust  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $hdrOwner = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];
        $addrId   = $this->seedUserAddress((int) $customer['id'], 305);

        // 1. Admin GET /admin/orders/{id}: 404 untuk tidak ada, lazy expiry saat expired, & 200 dengan no-store
        $this->getJson('/api/v1/admin/orders/999999', $hdrOwner)->assertStatus(404);
        $this->getJson('/api/v1/orders?tab[]=unpaid', $hdrCust)->assertStatus(422);
        $this->getJson('/api/v1/admin/orders?q[]=test', $hdrOwner)->assertStatus(422);

        $pPlant = $this->seedProduct('Anthurium Clarinervium', 150000, 120, 500, 1);
        $expOrder = $this->createExpeditionOrder($hdrCust, $pPlant, 2, $addrId);
        $expId    = (int) $expOrder['id'];

        // Set expired -> GET /admin/orders/{id} otomatis membatalkan dan mengembalikan stok ke 120
        $expiredSql = (new DateTimeImmutable('-3 minutes', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $this->db->table('orders')->where('id', $expId)->update(['expires_at' => $expiredSql]);

        $detailExpiredRes = $this->getJson("/api/v1/admin/orders/{$expId}", $hdrOwner);
        $detailExpiredRes->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($detailExpiredRes->response()->getHeaderLine('Cache-Control')));
        $detailExpiredData = $this->decodeJsonResponse($detailExpiredRes)['data'];
        $this->assertSame('cancelled', $detailExpiredData['status']);
        $this->assertNull($detailExpiredData['snap_token']);
        $this->assertSame('Budi Kolektor', $detailExpiredData['customer']['name']);
        $this->assertSame(120, (int) $this->db->table('products')->where('id', $pPlant)->get()->getRowArray()['stock']);

        // 2. Owner mengeksekusi alur ekspedisi processing -> shipped -> completed (tracking_number tetap terjaga) & validasi error
        $paidExp   = $this->createExpeditionOrder($hdrCust, $pPlant, 1, $addrId);
        $paidExpId = (int) $paidExp['id'];
        $this->markOrderPaid($paidExpId);

        // Payload JSON rusak -> 400 BAD_REQUEST
        $this->withHeaders([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ] + $hdrOwner)->withBody('{invalid-json')->call('PATCH', "/api/v1/admin/orders/{$paidExpId}/status")->assertStatus(400);

        // Tracking number < 3 char, > 100 char, karakter ilegal -> 422
        $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'AB',
        ], $hdrOwner)->assertStatus(422);
        $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status'          => 'shipped',
            'tracking_number' => str_repeat('X', 101),
        ], $hdrOwner)->assertStatus(422);
        $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'RESI@INVALID!',
        ], $hdrOwner)->assertStatus(422);

        $shippedByOwner = $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status'          => 'shipped',
            'tracking_number' => 'SICEPAT-889900',
        ], $hdrOwner);
        $shippedByOwner->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($shippedByOwner->response()->getHeaderLine('Cache-Control')));

        // Mengirim tracking_number saat status target completed ditolak 422
        $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status'          => 'completed',
            'tracking_number' => 'RESI-TIDAK-PERLU',
        ], $hdrOwner)->assertStatus(422);

        // Owner fallback shipped -> completed: tracking_number lama tetap dipertahankan
        $completedByOwner = $this->patchJson("/api/v1/admin/orders/{$paidExpId}/status", [
            'status' => 'completed',
        ], $hdrOwner);
        $completedByOwner->assertStatus(200);
        $completedData = $this->decodeJsonResponse($completedByOwner)['data'];
        $this->assertSame('completed', $completedData['status']);
        $this->assertSame('SICEPAT-889900', $completedData['tracking_number']);
        $this->assertNull($completedData['snap_token']);

        // 3. BuyAgain edge cases: ORDER_NOT_FOUND (404), PRODUCT_INACTIVE, OUT_OF_STOCK, & cap 99 unit
        $this->postJson('/api/v1/orders/999999/buy-again', [], $hdrCust)->assertStatus(404);

        $pBulk     = $this->seedProduct('Media Tanam Sekam', 15000, 150, 200, 0);
        $pInactive = $this->seedProduct('Pot Terakota', 35000, 10, 300, 0);
        $pOutStock = $this->seedProduct('Bibit Mawar Merah', 25000, 5, 150, 0);

        $this->postJson('/api/v1/cart/items', ['product_id' => $pBulk, 'quantity' => 5], $hdrCust)->assertStatus(201);
        $this->postJson('/api/v1/cart/items', ['product_id' => $pInactive, 'quantity' => 1], $hdrCust)->assertStatus(201);
        $this->postJson('/api/v1/cart/items', ['product_id' => $pOutStock, 'quantity' => 1], $hdrCust)->assertStatus(201);
        $cRows = $this->decodeJsonResponse($this->getJson('/api/v1/cart', $hdrCust))['data']['items'];
        $cIds  = array_map(static fn (array $r): int => (int) $r['id'], $cRows);

        $bulkOrderRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'cart',
            'cart_item_ids'      => $cIds,
            'fulfillment_method' => 'pickup',
        ], $hdrCust);
        $bulkOrderRes->assertStatus(201);
        $bulkOrderId = (int) $this->decodeJsonResponse($bulkOrderRes)['data']['id'];

        $this->db->table('orders')->where('id', $bulkOrderId)->update([
            'status'         => 'completed',
            'payment_status' => 'paid',
            'completed_at'   => gmdate('Y-m-d H:i:s'),
        ]);
        // Simulasikan pInactive nonaktif, pOutStock stok 0, dan cart saat ini sudah berisi 96 unit pBulk (cap 99 -> tambah maks 3!)
        $this->db->table('products')->where('id', $pInactive)->update(['is_active' => 0]);
        $this->db->table('products')->where('id', $pOutStock)->update(['stock' => 0]);
        $this->postJson('/api/v1/cart/items', ['product_id' => $pBulk, 'quantity' => 96], $hdrCust)->assertStatus(201);

        $buyRes = $this->postJson("/api/v1/orders/{$bulkOrderId}/buy-again", [], $hdrCust);
        $buyRes->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($buyRes->response()->getHeaderLine('Cache-Control')));
        $buyData = $this->decodeJsonResponse($buyRes)['data'];

        $this->assertCount(1, $buyData['added_items']);
        $this->assertSame($pBulk, $buyData['added_items'][0]['product_id']);
        $this->assertSame(3, $buyData['added_items'][0]['quantity_added']);
        $this->assertSame(99, $buyData['added_items'][0]['cart_quantity']);
        $this->assertTrue($buyData['added_items'][0]['capped']);

        $reasonsByPid = [];
        foreach ($buyData['skipped_items'] as $sk) {
            $reasonsByPid[(int) $sk['product_id']] = $sk['reason_code'];
        }
        $this->assertSame('PRODUCT_INACTIVE', $reasonsByPid[$pInactive] ?? null);
        $this->assertSame('OUT_OF_STOCK', $reasonsByPid[$pOutStock] ?? null);
    }

    /**
     * @param array<string, string> $headers
     *
     * @return array<string, mixed>
     */
    private function createPickupOrder(array $headers, int $productId, int $qty): array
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

    /**
     * @param array<string, string> $headers
     *
     * @return array<string, mixed>
     */
    private function createExpeditionOrder(array $headers, int $productId, int $qty, int $addressId): array
    {
        $res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $productId,
            'quantity'           => $qty,
            'fulfillment_method' => 'expedition',
            'address_id'         => $addressId,
            'courier_code'       => 'jne',
            'courier_service'    => 'REG',
        ], $headers);
        $res->assertStatus(201);

        return $this->decodeJsonResponse($res)['data'];
    }

    private function markOrderPaid(int $orderId): void
    {
        $now = gmdate('Y-m-d H:i:s');
        $this->db->table('orders')->where('id', $orderId)->update([
            'status'         => 'processing',
            'payment_status' => 'paid',
            'paid_at'        => $now,
            'updated_at'     => $now,
        ]);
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

    private function seedUserAddress(int $userId, int $subdistrictId): int
    {
        $now = gmdate('Y-m-d H:i:s');
        $this->db->table('user_addresses')->insert([
            'user_id'          => $userId,
            'label'            => 'Rumah',
            'recipient_name'   => 'Ani Pembeli',
            'recipient_phone'  => '081234567890',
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

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    private function patchJson(string $path, array $payload, array $headers = []): \CodeIgniter\Test\TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->call('PATCH', $path);
    }
}
