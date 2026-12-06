<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use CodeIgniter\Test\TestResponse;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeMidtransGateway;
use Tests\Support\FakeShippingRateGateway;

final class OrderCancellationsAndRefundApiTest extends CIUnitTestCase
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
        Services::resetSingle('orderCancellationService');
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
        Services::resetSingle('orderCancellationService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testCancellationAndOwnerRefundEndpointsEnforceStrictRbacAndAntiIdor(): void
    {
        $this->postJson('/api/v1/orders/1/cancel', [])->assertStatus(401);
        $this->getJson('/api/v1/admin/owner/cancellations')->assertStatus(401);
        $this->postJson('/api/v1/admin/owner/cancellations/1/approve', [])->assertStatus(401);
        $this->postJson('/api/v1/admin/owner/cancellations/1/reject', [])->assertStatus(401);
        $this->patchJson('/api/v1/admin/owner/cancellations/1/refund', ['refund_status' => 'completed'])->assertStatus(401);

        $custA = $this->createUserFixture(['role' => 'customer']);
        $custB = $this->createUserFixture(['role' => 'customer']);
        $staff = $this->createUserFixture(['role' => 'staff']);
        $owner = $this->createUserFixture(['role' => 'owner']);

        $hdrA     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($custA)];
        $hdrB     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($custB)];
        $hdrStaff = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $hdrOwner = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        // Customer & Staff WAJIB ditolak 403 di seluruh endpoint eksklusif Owner (RULE-11)
        foreach ([$hdrA, $hdrStaff] as $forbiddenHdr) {
            $this->getJson('/api/v1/admin/owner/cancellations', $forbiddenHdr)->assertStatus(403);
            $this->postJson('/api/v1/admin/owner/cancellations/1/approve', [], $forbiddenHdr)->assertStatus(403);
            $this->postJson('/api/v1/admin/owner/cancellations/1/reject', [], $forbiddenHdr)->assertStatus(403);
            $this->patchJson('/api/v1/admin/owner/cancellations/1/refund', ['refund_status' => 'completed'], $forbiddenHdr)->assertStatus(403);
        }

        // Staff & Owner ditolak 403 pada endpoint Customer cancel
        foreach ([$hdrStaff, $hdrOwner] as $adminHdr) {
            $this->postJson('/api/v1/orders/1/cancel', [], $adminHdr)->assertStatus(403);
        }

        // Path ID invalid (0 / non-numerik) -> 404
        $this->postJson('/api/v1/orders/0/cancel', [], $hdrA)->assertStatus(404);
        $this->postJson('/api/v1/admin/owner/cancellations/0/approve', [], $hdrOwner)->assertStatus(404);
        $this->postJson('/api/v1/admin/owner/cancellations/0/reject', [], $hdrOwner)->assertStatus(404);
        $this->patchJson('/api/v1/admin/owner/cancellations/0/refund', ['refund_status' => 'completed'], $hdrOwner)->assertStatus(404);

        // Anti-IDOR: Customer B tidak boleh membatalkan pesanan milik Customer A (404)
        $plantId = $this->seedProduct('Monstera Obliqua', 95000, 5);
        $orderA  = $this->createPickupOrder($hdrA, $plantId, 1);
        $orderId = (int) $orderA['id'];

        $resIdor = $this->postJson("/api/v1/orders/{$orderId}/cancel", [], $hdrB);
        $resIdor->assertStatus(404);
        $jsonIdor = $this->decodeJsonResponse($resIdor);
        self::assertSame('ORDER_NOT_FOUND', $jsonIdor['code'] ?? null);
    }

    public function testJsonPayloadValidationAndReasonSanitization(): void
    {
        $cust  = $this->createUserFixture(['role' => 'customer']);
        $owner = $this->createUserFixture(['role' => 'owner']);
        $hdrC  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($cust)];
        $hdrO  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        $plantId = $this->seedProduct('Calathea Orbifolia', 65000, 8);
        $order   = $this->createPickupOrder($hdrC, $plantId, 1);
        $orderId = (int) $order['id'];

        // Non-object JSON atau JSON rusak ditolak 400 BAD_REQUEST
        $this->rawJsonRequest('POST', "/api/v1/orders/{$orderId}/cancel", '[]', $hdrC)->assertStatus(400);
        $this->rawJsonRequest('POST', "/api/v1/orders/{$orderId}/cancel", '{broken', $hdrC)->assertStatus(400);
        $this->rawJsonRequest('POST', "/api/v1/admin/owner/cancellations/{$orderId}/approve", '[]', $hdrO)->assertStatus(400);
        $this->rawJsonRequest('POST', "/api/v1/admin/owner/cancellations/{$orderId}/reject", '"abc"', $hdrO)->assertStatus(400);

        // PATCH refund wajib object JSON non-kosong & nilai valid
        $this->rawJsonRequest('PATCH', "/api/v1/admin/owner/cancellations/{$orderId}/refund", '', $hdrO)->assertStatus(400);
        $this->patchJson("/api/v1/admin/owner/cancellations/{$orderId}/refund", ['refund_status' => 'pending'], $hdrO)->assertStatus(422);

        // reason non-string ditolak 422
        $this->postJson("/api/v1/orders/{$orderId}/cancel", ['reason' => 12345], $hdrC)->assertStatus(422);
        // reason < 5 char ditolak 422 walaupun pada pending_payment jika dikirim non-kosong
        $this->postJson("/api/v1/orders/{$orderId}/cancel", ['reason' => 'abc'], $hdrC)->assertStatus(422);
        // reason > 255 char UTF-8 ditolak 422
        $tooLong = str_repeat('ä', 256);
        $this->postJson("/api/v1/orders/{$orderId}/cancel", ['reason' => $tooLong], $hdrC)->assertStatus(422);

        // Pindahkan order ke paid processing untuk cek alasan kosong / whitespace + control chars -> 422
        $this->markOrderPaid($orderId);
        $this->rawJsonRequest('POST', "/api/v1/orders/{$orderId}/cancel", '', $hdrC)->assertStatus(422);
        $this->postJson("/api/v1/orders/{$orderId}/cancel", [], $hdrC)->assertStatus(422);
        $this->postJson("/api/v1/orders/{$orderId}/cancel", ['reason' => "  \t\n\0  "], $hdrC)->assertStatus(422);

        // Alasan sah dengan control chars distrip & whitespace dirapikan
        $resCancel = $this->postJson(
            "/api/v1/orders/{$orderId}/cancel",
            ['reason' => "  Salah\n\t pilih \0 pot   tanaman  "],
            $hdrC,
        );
        $resCancel->assertStatus(200);
        $jsonCancel = $this->decodeJsonResponse($resCancel);
        self::assertSame('cancel_requested', $jsonCancel['data']['status'] ?? null);
        self::assertSame('Salah pilih pot tanaman', $jsonCancel['data']['cancellation_reason'] ?? null);
        self::assertNotNull($jsonCancel['data']['cancellation_requested_at'] ?? null);
    }

    public function testCustomerInstantCancelPendingPaymentRestoresStockOnceAndHandlesExpiredOrder(): void
    {
        $cust = $this->createUserFixture(['role' => 'customer']);
        $hdrC = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($cust)];

        $plantId = $this->seedProduct('Ficus Lyrata', 120000, 10);

        // Order 1: belum expired -> batal instan + reason valid opsional menimpa pesan default + stok pulih
        $order1   = $this->createPickupOrder($hdrC, $plantId, 3);
        $order1Id = (int) $order1['id'];
        self::assertSame(7, $this->getProductStock($plantId));

        $resInstant = $this->postJson("/api/v1/orders/{$order1Id}/cancel", [
            'reason' => 'Ganti pilihan tanaman lain',
        ], $hdrC);
        $resInstant->assertStatus(200);
        self::assertStringContainsString('no-store', strtolower($resInstant->response()->getHeaderLine('Cache-Control')));

        $jsonInstant = $this->decodeJsonResponse($resInstant);
        self::assertSame('cancelled', $jsonInstant['data']['status'] ?? null);
        self::assertSame('cancelled', $jsonInstant['data']['payment_status'] ?? null);
        self::assertArrayHasKey('refund_status', $jsonInstant['data']);
        self::assertNull($jsonInstant['data']['refund_status']);
        self::assertSame('Ganti pilihan tanaman lain', $jsonInstant['data']['cancellation_reason'] ?? null);
        self::assertNotNull($jsonInstant['data']['cancelled_at'] ?? null);
        self::assertArrayHasKey('snap_token', $jsonInstant['data']);
        self::assertNull($jsonInstant['data']['snap_token']);
        self::assertSame(10, $this->getProductStock($plantId));

        // Order 1b: body kosong '' pada pending_payment memakai alasan default
        $order1b   = $this->createPickupOrder($hdrC, $plantId, 1);
        $order1bId = (int) $order1b['id'];
        $resDef    = $this->rawJsonRequest('POST', "/api/v1/orders/{$order1bId}/cancel", '', $hdrC);
        $resDef->assertStatus(200);
        $jsonDef = $this->decodeJsonResponse($resDef);
        self::assertSame('Dibatalkan oleh pelanggan sebelum pembayaran.', $jsonDef['data']['cancellation_reason'] ?? null);
        self::assertSame(10, $this->getProductStock($plantId));

        // Coba batalkan ulang order yang sudah cancelled -> 409 ORDER_NOT_CANCELABLE, stok tidak berubah
        $resDouble = $this->postJson("/api/v1/orders/{$order1Id}/cancel", [], $hdrC);
        $resDouble->assertStatus(409);
        $jsonDouble = $this->decodeJsonResponse($resDouble);
        self::assertSame('ORDER_NOT_CANCELABLE', $jsonDouble['code'] ?? null);
        self::assertSame(10, $this->getProductStock($plantId));

        // Order 2: sudah melewati expires_at -> transisi expire atomik (payment_status='expired' + stok pulih) & HTTP 409 ORDER_PAYMENT_EXPIRED
        $order2   = $this->createPickupOrder($hdrC, $plantId, 4);
        $order2Id = (int) $order2['id'];
        self::assertSame(6, $this->getProductStock($plantId));

        $pastExpiredAt = (new DateTimeImmutable('-10 minutes', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
        $this->db->table('orders')->where('id', $order2Id)->update(['expires_at' => $pastExpiredAt]);

        $resExpired = $this->postJson("/api/v1/orders/{$order2Id}/cancel", [], $hdrC);
        $resExpired->assertStatus(409);
        $jsonExpired = $this->decodeJsonResponse($resExpired);
        self::assertSame('ORDER_PAYMENT_EXPIRED', $jsonExpired['code'] ?? null);

        $row2 = $this->db->table('orders')->where('id', $order2Id)->get()->getRowArray();
        self::assertSame('cancelled', $row2['status'] ?? null);
        self::assertSame('expired', $row2['payment_status'] ?? null);
        self::assertSame('Melewati batas waktu pembayaran 1 jam.', $row2['cancellation_reason'] ?? null);
        self::assertArrayHasKey('refund_status', $row2);
        self::assertNull($row2['refund_status']);
        self::assertNotNull($row2['stock_restored_at'] ?? null);
        self::assertSame(10, $this->getProductStock($plantId));
    }

    public function testFullOwnerApprovalRejectionRefundLifecycleAndIdempotency(): void
    {
        $cust  = $this->createUserFixture(['role' => 'customer', 'name' => 'Rina Kolektor']);
        $staff = $this->createUserFixture(['role' => 'staff']);
        $owner = $this->createUserFixture(['role' => 'owner']);

        $hdrC     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($cust)];
        $hdrStaff = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $hdrO     = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        $plantId = $this->seedProduct('Anthurium Clarinervium', 240000, 6);
        $order   = $this->createPickupOrder($hdrC, $plantId, 2);
        $orderId = (int) $order['id'];
        $this->markOrderPaid($orderId);
        self::assertSame(4, $this->getProductStock($plantId));

        // Approve & reject pada status processing (bukan cancel_requested) ditolak 409
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderId}/approve", [], $hdrO)->assertStatus(409);
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderId}/reject", [], $hdrO)->assertStatus(409);

        // 1. Customer ajukan batal ber-alasan pada status processing -> cancel_requested
        $resReq = $this->postJson("/api/v1/orders/{$orderId}/cancel", [
            'reason' => 'Ingin ubah alamat pengiriman ke luar kota',
        ], $hdrC);
        $resReq->assertStatus(200);

        // Staff tidak boleh ubah status pengiriman saat cancel_requested (409 ORDER_CANCELLATION_PENDING)
        $resStaffShip = $this->patchJson("/api/v1/admin/orders/{$orderId}/status", [
            'status' => 'ready_for_pickup',
        ], $hdrStaff);
        $resStaffShip->assertStatus(409);

        // Customer tidak boleh ajukan batal ulang saat cancel_requested (409 ORDER_NOT_CANCELABLE)
        $this->postJson("/api/v1/orders/{$orderId}/cancel", [
            'reason' => 'Alasan tambahan kedua',
        ], $hdrC)->assertStatus(409);

        // 2. Owner meninjau di tab default pending
        $resListPending = $this->getJson('/api/v1/admin/owner/cancellations', $hdrO);
        $resListPending->assertStatus(200);
        $jsonListPending = $this->decodeJsonResponse($resListPending);
        self::assertSame(1, $jsonListPending['meta']['total'] ?? null);
        self::assertSame($orderId, $jsonListPending['data'][0]['id'] ?? null);
        self::assertSame('Rina Kolektor', $jsonListPending['data'][0]['customer']['name'] ?? null);
        self::assertArrayHasKey('snap_token', $jsonListPending['data'][0]);
        self::assertNull($jsonListPending['data'][0]['snap_token']);

        // 3. Owner menolak -> kembali ke processing, stok tetap 4, audit trail tersimpan
        $resReject = $this->rawJsonRequest('POST', "/api/v1/admin/owner/cancellations/{$orderId}/reject", '', $hdrO);
        $resReject->assertStatus(200);
        $jsonReject = $this->decodeJsonResponse($resReject);
        self::assertSame('processing', $jsonReject['data']['status'] ?? null);
        self::assertSame((int) $owner['id'], $jsonReject['data']['cancellation_reviewed_by'] ?? null);
        self::assertNotNull($jsonReject['data']['cancellation_reviewed_at'] ?? null);
        self::assertSame('Ingin ubah alamat pengiriman ke luar kota', $jsonReject['data']['cancellation_reason'] ?? null);
        self::assertSame(4, $this->getProductStock($plantId));

        // Reject ulang ditolak 409 INVALID_ORDER_STATUS_TRANSITION
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderId}/reject", [], $hdrO)->assertStatus(409);

        // 4. Customer mengajukan ulang setelah ditolak -> menimpa reason & me-reset reviewed_by/at menjadi null
        $resReq2 = $this->postJson("/api/v1/orders/{$orderId}/cancel", [
            'reason' => 'Batal karena jadwal perjalanan mendadak',
        ], $hdrC);
        $resReq2->assertStatus(200);
        $jsonReq2 = $this->decodeJsonResponse($resReq2);
        self::assertSame('cancel_requested', $jsonReq2['data']['status'] ?? null);
        self::assertSame('Batal karena jadwal perjalanan mendadak', $jsonReq2['data']['cancellation_reason'] ?? null);
        self::assertArrayHasKey('cancellation_reviewed_by', $jsonReq2['data']);
        self::assertNull($jsonReq2['data']['cancellation_reviewed_by']);
        self::assertArrayHasKey('cancellation_reviewed_at', $jsonReq2['data']);
        self::assertNull($jsonReq2['data']['cancellation_reviewed_at']);

        // 5. Owner menyetujui pembatalan (dengan raw body kosong '') -> cancelled + stok pulih (4 -> 6) + refund_status = pending
        $resApprove = $this->rawJsonRequest('POST', "/api/v1/admin/owner/cancellations/{$orderId}/approve", '', $hdrO);
        $resApprove->assertStatus(200);
        $jsonApprove = $this->decodeJsonResponse($resApprove);
        self::assertSame('cancelled', $jsonApprove['data']['status'] ?? null);
        self::assertSame('paid', $jsonApprove['data']['payment_status'] ?? null);
        self::assertSame('pending', $jsonApprove['data']['refund_status'] ?? null);
        self::assertSame((int) $owner['id'], $jsonApprove['data']['cancellation_reviewed_by'] ?? null);
        self::assertNotNull($jsonApprove['data']['cancellation_reviewed_at'] ?? null);
        self::assertNotNull($jsonApprove['data']['cancelled_at'] ?? null);
        self::assertSame(6, $this->getProductStock($plantId));

        // Setelah approve, order hilang dari tab pending
        $resTabPendingAfter = $this->getJson('/api/v1/admin/owner/cancellations?tab=pending', $hdrO);
        $resTabPendingAfter->assertStatus(200);
        self::assertSame(0, $this->decodeJsonResponse($resTabPendingAfter)['meta']['total'] ?? null);

        // Approve ulang ditolak 409 dan stok tetap 6
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderId}/approve", [], $hdrO)->assertStatus(409);
        self::assertSame(6, $this->getProductStock($plantId));

        // Tab approved_refund_pending berisi order ini
        $resTabPendingRefund = $this->getJson('/api/v1/admin/owner/cancellations?tab=approved_refund_pending', $hdrO);
        $resTabPendingRefund->assertStatus(200);
        $jsonTabPendingRefund = $this->decodeJsonResponse($resTabPendingRefund);
        self::assertSame(1, $jsonTabPendingRefund['meta']['total'] ?? null);

        // 6. Owner menandai refund selesai -> refund_status = completed
        $resRefund = $this->patchJson(
            "/api/v1/admin/owner/cancellations/{$orderId}/refund",
            ['refund_status' => 'completed'],
            $hdrO,
        );
        $resRefund->assertStatus(200);
        $jsonRefund = $this->decodeJsonResponse($resRefund);
        self::assertSame('completed', $jsonRefund['data']['refund_status'] ?? null);

        // Refund ulang ditolak 409 REFUND_ALREADY_COMPLETED
        $resRefundAgain = $this->patchJson(
            "/api/v1/admin/owner/cancellations/{$orderId}/refund",
            ['refund_status' => 'completed'],
            $hdrO,
        );
        $resRefundAgain->assertStatus(409);
        $jsonRefundAgain = $this->decodeJsonResponse($resRefundAgain);
        self::assertSame('REFUND_ALREADY_COMPLETED', $jsonRefundAgain['code'] ?? null);
    }

    public function testNonCancelableStatusesStockIdempotencyAndListingExclusion(): void
    {
        $cust  = $this->createUserFixture(['role' => 'customer']);
        $staff = $this->createUserFixture(['role' => 'staff']);
        $owner = $this->createUserFixture(['role' => 'owner']);
        $hdrC  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($cust)];
        $hdrS  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($staff)];
        $hdrO  = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($owner)];

        $plantId = $this->seedProduct('Aglaonema_100% Merah', 110000, 12);

        // Order A: ready_for_pickup tidak boleh dibatalkan sepihak customer (RULE-7 -> 409 ORDER_NOT_CANCELABLE)
        $orderA   = $this->createPickupOrder($hdrC, $plantId, 1);
        $orderAId = (int) $orderA['id'];
        $this->markOrderPaid($orderAId);
        $this->patchJson("/api/v1/admin/orders/{$orderAId}/status", ['status' => 'ready_for_pickup'], $hdrS)->assertStatus(200);
        $this->postJson("/api/v1/orders/{$orderAId}/cancel", ['reason' => 'Sudah telat mau batal'], $hdrC)->assertStatus(409);

        // Order B: batal instan sebelum bayar (unpaid/cancelled) TIDAK boleh bocor ke listing Owner (tab=all)
        $orderB   = $this->createPickupOrder($hdrC, $plantId, 2);
        $orderBId = (int) $orderB['id'];
        $this->postJson("/api/v1/orders/{$orderBId}/cancel", [], $hdrC)->assertStatus(200);
        $this->patchJson("/api/v1/admin/orders/{$orderBId}/status", ['status' => 'completed'], $hdrS)->assertStatus(409);
        // Refund pada order cancelled unpaid ditolak 409; approve/reject pada cancelled unpaid dan pending_payment juga ditolak 409
        $this->patchJson("/api/v1/admin/owner/cancellations/{$orderBId}/refund", ['refund_status' => 'completed'], $hdrO)->assertStatus(409);
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderBId}/approve", [], $hdrO)->assertStatus(409);
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderBId}/reject", [], $hdrO)->assertStatus(409);

        $orderUnpaid   = $this->createPickupOrder($hdrC, $plantId, 1);
        $orderUnpaidId = (int) $orderUnpaid['id'];
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderUnpaidId}/approve", [], $hdrO)->assertStatus(409);
        $this->postJson("/api/v1/admin/owner/cancellations/{$orderUnpaidId}/reject", [], $hdrO)->assertStatus(409);

        // Query tab invalid ditolak 422 VALIDATION_ERROR
        $this->getJson('/api/v1/admin/owner/cancellations?tab=tidak_valid', $hdrO)->assertStatus(422);

        // Order C: approve ketika webhook refund lebih dulu mengisi refund_status='completed' tidak men-downgrade ke 'pending'
        $orderC   = $this->createPickupOrder($hdrC, $plantId, 1);
        $orderCId = (int) $orderC['id'];
        $this->markOrderPaid($orderCId);
        $this->postJson("/api/v1/orders/{$orderCId}/cancel", ['reason' => 'Webhook refund sudah duluan'], $hdrC)->assertStatus(200);
        $this->db->table('orders')->where('id', $orderCId)->update(['refund_status' => 'completed']);
        $resApproveWebhookFirst = $this->postJson("/api/v1/admin/owner/cancellations/{$orderCId}/approve", [], $hdrO);
        $resApproveWebhookFirst->assertStatus(200);
        $jsonWF = $this->decodeJsonResponse($resApproveWebhookFirst);
        self::assertSame('completed', $jsonWF['data']['refund_status'] ?? null);

        // Uji restoreLockedOrderStock idempoten ketika stock_restored_at sudah terisi
        $stockBefore = $this->getProductStock($plantId);
        $lockedRow   = $this->db->table('orders')->where('id', $orderCId)->get()->getRowArray();
        self::assertNotNull($lockedRow['stock_restored_at'] ?? null);
        $restoredTs = Services::orderPaymentService()->restoreLockedOrderStock($lockedRow, gmdate('Y-m-d H:i:s'));
        self::assertSame($lockedRow['stock_restored_at'], $restoredTs);
        self::assertSame($stockBefore, $this->getProductStock($plantId));

        // Uji listing Owner tab=all & pencarian literal wildcard q='100%' hanya mengembalikan Order C (bukan Order B)
        $resAll = $this->getJson('/api/v1/admin/owner/cancellations?tab=all&q=100%25', $hdrO);
        $resAll->assertStatus(200);
        $jsonAll = $this->decodeJsonResponse($resAll);
        self::assertSame(1, $jsonAll['meta']['total'] ?? null);
        self::assertSame($orderCId, $jsonAll['data'][0]['id'] ?? null);

        $resRefundCompleted = $this->getJson('/api/v1/admin/owner/cancellations?tab=refund_completed', $hdrO);
        $resRefundCompleted->assertStatus(200);
        $jsonRC = $this->decodeJsonResponse($resRefundCompleted);
        self::assertSame(1, $jsonRC['meta']['total'] ?? null);

        // Query filter invalid (tab invalid & per_page=999) ditolak 422 VALIDATION_ERROR
        $this->getJson('/api/v1/admin/owner/cancellations?tab=invalid', $hdrO)->assertStatus(422);
        $this->getJson('/api/v1/admin/owner/cancellations?per_page=999', $hdrO)->assertStatus(422);

        // Anomali status processing tapi payment_status unpaid ditolak 409 ORDER_NOT_CANCELABLE
        $orderUnpaidProc   = $this->createPickupOrder($hdrC, $plantId, 1);
        $orderUnpaidProcId = (int) $orderUnpaidProc['id'];
        $this->db->table('orders')->where('id', $orderUnpaidProcId)->update(['status' => 'processing', 'payment_status' => 'unpaid']);
        $this->postJson("/api/v1/orders/{$orderUnpaidProcId}/cancel", ['reason' => 'Status anomali tidak valid'], $hdrC)->assertStatus(409);

        // Order expired tidak boleh di-refund (409)
        $this->db->table('orders')->where('id', $orderBId)->update(['payment_status' => 'expired']);
        $this->patchJson("/api/v1/admin/owner/cancellations/{$orderBId}/refund", ['refund_status' => 'completed'], $hdrO)->assertStatus(409);
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    protected function postJson(string $path, array $payload, array $headers = []): TestResponse
    {
        $rawBody = $payload === [] ? '{}' : json_encode($payload, JSON_THROW_ON_ERROR);

        return $this->rawJsonRequest('POST', $path, $rawBody, $headers);
    }

    /**
     * @param array<string, string> $headers
     *
     * @return array<string, mixed>
     */
    private function createPickupOrder(array $headers, int $productId, int $qty): array
    {
        $this->seedStoreSettings(101, 5000);

        $resOrder = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $productId,
            'quantity'           => $qty,
            'fulfillment_method' => 'pickup',
        ], $headers);
        $resOrder->assertStatus(201);
        $orderJson = $this->decodeJsonResponse($resOrder);

        return $orderJson['data'];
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

    private function getProductStock(int $productId): int
    {
        $row = $this->db->table('products')->where('id', $productId)->get()->getRowArray();

        return (int) ($row['stock'] ?? -1);
    }

    private function seedProduct(string $name, int $price, int $stock): int
    {
        $now = gmdate('Y-m-d H:i:s');
        $cat = $this->db->table('categories')->where('slug', 'tanaman-hias')->get()->getRowArray();
        if ($cat === null) {
            $this->db->table('categories')->insert([
                'name'       => 'Tanaman Hias',
                'slug'       => 'tanaman-hias',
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
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => 1,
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
        }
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
}
