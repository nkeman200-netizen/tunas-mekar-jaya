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
use Tests\Support\FakeFcmGateway;
use Tests\Support\FakeMidtransGateway;
use Tests\Support\FakeShippingRateGateway;

final class NotificationsAndDeviceTokensApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    private const WEBHOOK_SERVER_KEY = 'SB-Mid-server-notif-test-key-2026';

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeShippingRateGateway $fakeShipping;
    private FakeMidtransGateway $fakeMidtrans;
    private FakeFcmGateway $fakeFcm;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->setTestEnv('MIDTRANS_SERVER_KEY', self::WEBHOOK_SERVER_KEY);

        $this->fakeShipping = new FakeShippingRateGateway();
        $this->fakeMidtrans = new FakeMidtransGateway();
        $this->fakeFcm      = new FakeFcmGateway();

        Services::injectMock('shippingRateGateway', $this->fakeShipping);
        Services::injectMock('midtransGateway', $this->fakeMidtrans);
        Services::injectMock('fcmGateway', $this->fakeFcm);
        Services::resetSingle('notificationService');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('midtransWebhookService');
        Services::resetSingle('orderAutoCancelService');
        Services::resetSingle('cartService');
        Services::resetSingle('orderTrackingService');
        Services::resetSingle('adminOrderService');
        Services::resetSingle('orderCancellationService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('fcmGateway');
        Services::resetSingle('notificationService');
        Services::resetSingle('shippingRateGateway');
        Services::resetSingle('midtransGateway');
        Services::resetSingle('checkoutService');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('midtransWebhookService');
        Services::resetSingle('orderAutoCancelService');
        Services::resetSingle('cartService');
        Services::resetSingle('orderTrackingService');
        Services::resetSingle('adminOrderService');
        Services::resetSingle('orderCancellationService');
        $this->setTestEnv('MIDTRANS_SERVER_KEY', null);
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testDeviceTokensAndNotificationsRequireAuthAndEnforceValidation(): void
    {
        $this->post('/api/v1/device-tokens')->assertStatus(401);
        $this->call('DELETE', '/api/v1/device-tokens')->assertStatus(401);
        $this->get('/api/v1/notifications')->assertStatus(401);
        $this->get('/api/v1/notifications/unread-count')->assertStatus(401);
        $this->call('PATCH', '/api/v1/notifications/1/read')->assertStatus(401);
        $this->call('PATCH', '/api/v1/notifications/read-all')->assertStatus(401);

        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'notif-val@example.com']);
        $jwt      = $this->issueJwtForUserRow($customer);

        // Token terlalu pendek (< 32) & mengandung whitespace -> 422
        $resShort = $this->callJson('POST', '/api/v1/device-tokens', ['token' => 'too-short', 'platform' => 'android'], $jwt);
        $resShort->assertStatus(422);

        $resSpace = $this->callJson('POST', '/api/v1/device-tokens', [
            'token'    => 'token with space 123456789012345678901234567890',
            'platform' => 'android',
        ], $jwt);
        $resSpace->assertStatus(422);

        // Invalid path id <= 0 -> 404
        $this->callJson('PATCH', '/api/v1/notifications/0/read', [], $jwt)
            ->assertStatus(404);
    }

    public function testDeviceTokenUpsertReclaimsOwnershipCapsAt10AndRevokesOnSecurityEvents(): void
    {
        $custA = $this->createUserFixture(['role' => 'customer', 'email' => 'tok-a@example.com']);
        $custB = $this->createUserFixture(['role' => 'customer', 'email' => 'tok-b@example.com']);
        $jwtA  = $this->issueJwtForUserRow($custA);
        $jwtB  = $this->issueJwtForUserRow($custB);

        $sharedToken = str_repeat('a', 40);

        // Customer A daftar token -> response tidak mengembalikan token mentah
        $resA = $this->callJson('POST', '/api/v1/device-tokens', [
            'token'       => $sharedToken,
            'platform'    => 'android',
            'device_name' => 'Pixel 7',
        ], $jwtA);
        $resA->assertStatus(200);
        $dataA = $this->decodeJsonResponse($resA)['data'];
        $this->assertArrayNotHasKey('token', $dataA);
        $this->assertArrayNotHasKey('token_masked', $dataA);
        $this->assertTrue((bool) $dataA['is_active']);

        // Customer B login di perangkat fisik yang sama & kirim token identik -> diambil alih ke Customer B
        $resB = $this->callJson('POST', '/api/v1/device-tokens', [
            'token'    => $sharedToken,
            'platform' => 'android',
        ], $jwtB);
        $resB->assertStatus(200);

        $row = $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $sharedToken))->get()->getRowArray();
        $this->assertNotNull($row);
        $this->assertSame((int) $custB['id'], (int) $row['user_id']);
        $this->assertSame(1, (int) $row['is_active']);

        // Customer A mencoba DELETE token yang kini milik Customer B -> anti-IDOR, tidak menonaktifkan
        $delFail = $this->callJson('DELETE', '/api/v1/device-tokens', ['token' => $sharedToken], $jwtA);
        $delFail->assertStatus(200);
        $this->assertFalse((bool) $this->decodeJsonResponse($delFail)['data']['deactivated']);

        $rowStillActive = $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $sharedToken))->get()->getRowArray();
        $this->assertSame(1, (int) $rowStillActive['is_active']);

        // Cap maks 10 token aktif per user (Customer B tambah 10 token lain -> total 11 -> paling lama dinonaktifkan)
        for ($i = 1; $i <= 10; $i++) {
            $tok = 'cust-b-device-token-' . str_pad((string) $i, 20, '0', STR_PAD_LEFT);
            $this->callJson('POST', '/api/v1/device-tokens', ['token' => $tok, 'platform' => 'android'], $jwtB)
                ->assertStatus(200);
        }

        $activeCount = $this->db->table('fcm_tokens')
            ->where('user_id', (int) $custB['id'])
            ->where('is_active', 1)
            ->countAllResults();
        $this->assertSame(10, $activeCount);

        // Staff dinonaktifkan oleh Owner -> seluruh FCM token Staff langsung nonaktif
        $owner    = $this->createUserFixture(['role' => 'owner', 'email' => 'owner-fcm@example.com']);
        $staff    = $this->createUserFixture(['role' => 'staff', 'email' => 'staff-fcm@example.com']);
        $jwtOwner = $this->issueJwtForUserRow($owner);
        $jwtStaff = $this->issueJwtForUserRow($staff);

        $staffToken = 'staff-device-token-012345678901234567890123456';
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $staffToken, 'platform' => 'android'], $jwtStaff)
            ->assertStatus(200);

        $this->callJson('PATCH', '/api/v1/admin/staff/' . $staff['id'] . '/status', ['is_active' => false], $jwtOwner)
            ->assertStatus(200);

        $staffTokenRow = $this->db->table('fcm_tokens')->where('user_id', (int) $staff['id'])->get()->getRowArray();
        $this->assertSame(0, (int) $staffTokenRow['is_active']);
    }

    public function testOrderLifecycleDispatchesDeduplicatedNotificationsAndInboxEndpointsWork(): void
    {
        $owner    = $this->createUserFixture(['role' => 'owner', 'email' => 'owner-notif@example.com']);
        $staff    = $this->createUserFixture(['role' => 'staff', 'email' => 'staff-notif@example.com']);
        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'cust-notif@example.com']);
        $other    = $this->createUserFixture(['role' => 'customer', 'email' => 'other-notif@example.com']);

        $jwtOwner = $this->issueJwtForUserRow($owner);
        $jwtStaff = $this->issueJwtForUserRow($staff);
        $jwtCust  = $this->issueJwtForUserRow($customer);
        $jwtOther = $this->issueJwtForUserRow($other);

        $custValidToken  = 'cust-valid-fcm-token-012345678901234567890123';
        $custDeadToken   = 'cust-dead-fcm-token-0123456789012345678901234';
        $ownerValidToken = 'owner-valid-fcm-token-0123456789012345678901';

        $this->fakeFcm->failuresByToken[$custDeadToken] = [
            'code'        => 'UNREGISTERED',
            'http_status' => 404,
            'message'     => 'Requested entity was not found.',
        ];

        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $custValidToken, 'platform' => 'android'], $jwtCust)
            ->assertStatus(200);
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $custDeadToken, 'platform' => 'android'], $jwtCust)
            ->assertStatus(200);
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $ownerValidToken, 'platform' => 'android'], $jwtOwner)
            ->assertStatus(200);

        $order = $this->seedPendingOrder((int) $customer['id']);

        // 1. Webhook settlement + duplicate webhook -> hanya 1 notification inbox & 1 push per token aktif
        $this->sendMidtransWebhook($order['midtrans_order_id'], 'settlement', '200', (string) $order['total_amount'])
            ->assertStatus(200);
        $this->sendMidtransWebhook($order['midtrans_order_id'], 'settlement', '200', (string) $order['total_amount'])
            ->assertStatus(200);

        // Token dead harus otomatis dinonaktifkan saat UNREGISTERED (dan transaksi webhook tetap 200)
        $deadRow = $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $custDeadToken))->get()->getRowArray();
        $this->assertSame(0, (int) $deadRow['is_active']);

        $paidCount = $this->db->table('notifications')
            ->where('user_id', (int) $customer['id'])
            ->where('type', 'payment_paid')
            ->countAllResults();
        $this->assertSame(1, $paidCount);

        // 2. Customer ajukan pembatalan -> Owner menerima notifikasi `cancellation_requested`
        $this->callJson('POST', '/api/v1/orders/' . $order['id'] . '/cancel', ['reason' => 'Ingin ganti ke ukuran pot lebih besar'], $jwtCust)
            ->assertStatus(200);

        $ownerInbox = $this->getJson('/api/v1/notifications', ['Authorization' => "Bearer {$jwtOwner}"]);
        $ownerInbox->assertStatus(200);
        $ownerItems = $this->decodeJsonResponse($ownerInbox)['data'];
        $this->assertCount(1, $ownerItems);
        $this->assertSame('cancellation_requested', $ownerItems[0]['type']);

        // 3. Owner tolak -> Admin kirim + resi -> Customer terima notifikasi `cancellation_rejected` & `order_shipped`
        $this->callJson('POST', '/api/v1/admin/owner/cancellations/' . $order['id'] . '/reject', [], $jwtOwner)
            ->assertStatus(200);

        $this->callJson('PATCH', '/api/v1/admin/orders/' . $order['id'] . '/status', [
            'status'          => 'shipped',
            'tracking_number' => 'JNE-TMJ-998877',
        ], $jwtStaff)->assertStatus(200);

        // Cek Inbox & unread-count Customer + anti-IDOR Other
        $unreadRes = $this->getJson('/api/v1/notifications/unread-count', ['Authorization' => "Bearer {$jwtCust}"]);
        $unreadRes->assertStatus(200);
        $this->assertSame(3, (int) $this->decodeJsonResponse($unreadRes)['data']['unread_count']);

        $listRes = $this->getJson('/api/v1/notifications?unread_only=1', ['Authorization' => "Bearer {$jwtCust}"]);
        $listRes->assertStatus(200);
        $custList = $this->decodeJsonResponse($listRes);
        $this->assertCount(3, $custList['data']);
        $firstNotifId = (int) $custList['data'][0]['id'];
        $this->assertSame('order_shipped', $custList['data'][0]['type']);
        $this->assertStringContainsString('JNE-TMJ-998877', $custList['data'][0]['body']);

        // Other tidak boleh mark read milik Customer -> 404
        $this->callJson('PATCH', "/api/v1/notifications/{$firstNotifId}/read", [], $jwtOther)
            ->assertStatus(404);

        // Customer mark 1 read (idempoten) -> unread_count turun jadi 2
        $readOne = $this->callJson('PATCH', "/api/v1/notifications/{$firstNotifId}/read", [], $jwtCust);
        $readOne->assertStatus(200);
        $readOneData = $this->decodeJsonResponse($readOne)['data'];
        $this->assertTrue((bool) $readOneData['notification']['is_read']);
        $this->assertSame(2, (int) $readOneData['unread_count']);

        // Customer read-all -> updated_count=2, unread_count=0
        $readAll = $this->callJson('PATCH', '/api/v1/notifications/read-all', [], $jwtCust);
        $readAll->assertStatus(200);
        $readAllData = $this->decodeJsonResponse($readAll)['data'];
        $this->assertSame(2, (int) $readAllData['updated_count']);
        $this->assertSame(0, (int) $readAllData['unread_count']);
    }

    public function testExpired409CancelAndFcmOutageNeverBreakMainOrderTransaction(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer', 'email' => 'cust-exp@example.com']);
        $jwtCust  = $this->issueJwtForUserRow($customer);

        $this->callJson('POST', '/api/v1/device-tokens', [
            'token'    => 'cust-outage-token-01234567890123456789012345',
            'platform' => 'android',
        ], $jwtCust)->assertStatus(200);

        // Simulasikan FCM down 503 total
        $this->fakeFcm->globalFailureMessage = 'FCM service unavailable';
        $this->fakeFcm->globalFailureStatus  = 503;

        $order = $this->seedPendingOrder((int) $customer['id'], expired: true);

        // Customer coba cancel order yang sudah lewat expires_at -> tetap commit expire & balas 409 + notif order_expired tersimpan!
        $resCancel = $this->callJson('POST', '/api/v1/orders/' . $order['id'] . '/cancel', [], $jwtCust);
        $resCancel->assertStatus(409);
        $this->assertSame('ORDER_PAYMENT_EXPIRED', $this->decodeJsonResponse($resCancel)['code'] ?? null);

        $expNotif = $this->db->table('notifications')
            ->where('user_id', (int) $customer['id'])
            ->where('type', 'order_expired')
            ->get()
            ->getRowArray();
        $this->assertNotNull($expNotif);

        // Tambah token ke-2 lalu uji early break systemic outage saat pembatalan order lain: cukup 1 attempt per dispatch!
        $this->callJson('POST', '/api/v1/device-tokens', [
            'token'    => 'cust-outage-token-2-0123456789012345678901234',
            'platform' => 'android',
        ], $jwtCust)->assertStatus(200);

        $this->fakeFcm->sentMessages = [];
        $order2 = $this->seedPendingOrder((int) $customer['id'], expired: false);
        $this->callJson('POST', '/api/v1/orders/' . $order2['id'] . '/cancel', [], $jwtCust)->assertStatus(200);
        // Karena token pertama melempar 503 systemic failure, loop early-break sehingga sentMessages hanya 1!
        $this->assertCount(1, $this->fakeFcm->sentMessages);
    }

    public function testAuthSecurityHooksRevokeTokensAndRemainingLifecycleEventsDispatchNotifications(): void
    {
        $owner    = $this->createUserFixture(['role' => 'owner', 'email' => 'owner-full@example.com']);
        $staff    = $this->createUserFixture(['role' => 'staff', 'email' => 'staff-full@example.com']);
        $customer = $this->createUserFixture([
            'role'           => 'customer',
            'email'          => 'cust-full@example.com',
            'plain_password' => 'RahasiaAwal#2026!',
        ]);

        $jwtOwner = $this->issueJwtForUserRow($owner);
        $jwtStaff = $this->issueJwtForUserRow($staff);
        $jwtCust  = $this->issueJwtForUserRow($customer);

        // 1. Hook changePassword mencabut fcm_tokens
        $tok1 = 'cust-chg-pass-token-01234567890123456789012345';
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $tok1, 'platform' => 'android'], $jwtCust)->assertStatus(200);
        $chgRes = $this->callJson('PUT', '/api/v1/auth/password', [
            'current_password' => 'RahasiaAwal#2026!',
            'new_password'     => 'RahasiaBaru#2026!',
        ], $jwtCust);
        $chgRes->assertStatus(200);
        $this->assertSame(
            0,
            (int) $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $tok1))->get()->getRowArray()['is_active'],
        );

        // 2. Hook resetPassword mencabut fcm_tokens
        $jwtCust = $this->issueJwtForUserRow($this->db->table('users')->where('id', (int) $customer['id'])->get()->getRowArray());
        $tok2    = 'cust-rst-pass-token-01234567890123456789012345';
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $tok2, 'platform' => 'android'], $jwtCust)->assertStatus(200);
        $otp = $this->createOtpFixture((int) $customer['id']);
        $this->postJson('/api/v1/auth/reset-password', [
            'email'        => 'cust-full@example.com',
            'otp'          => $otp['otp'],
            'new_password' => 'RahasiaReset#2026!',
        ])->assertStatus(200);
        $this->assertSame(
            0,
            (int) $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $tok2))->get()->getRowArray()['is_active'],
        );

        // 3. Hook REFRESH_TOKEN_REUSED mencabut fcm_tokens
        $jwtCust = $this->issueJwtForUserRow($this->db->table('users')->where('id', (int) $customer['id'])->get()->getRowArray());
        $tok3    = 'cust-reuse-token-0123456789012345678901234567';
        $this->callJson('POST', '/api/v1/device-tokens', ['token' => $tok3, 'platform' => 'android'], $jwtCust)->assertStatus(200);
        $revokedRefresh = $this->createRefreshTokenFixture((int) $customer['id'], ['revoked_at' => date('Y-m-d H:i:s', time() - 60)]);
        $this->postJson('/api/v1/auth/refresh', ['refresh_token' => $revokedRefresh['plain']])->assertStatus(401);
        $this->assertSame(
            0,
            (int) $this->db->table('fcm_tokens')->where('token_hash', hash('sha256', $tok3))->get()->getRowArray()['is_active'],
        );

        // 4. Lifecycle events: payment_failed -> pickup ready_for_pickup -> confirmReceived(order_completed) + approve/refund_completed + late_payment_refund_pending
        $jwtCust     = $this->issueJwtForUserRow($this->db->table('users')->where('id', (int) $customer['id'])->get()->getRowArray());
        $orderPickup = $this->seedPendingOrder((int) $customer['id'], expired: false, method: 'pickup');
        $this->sendMidtransWebhook($orderPickup['midtrans_order_id'], 'deny', '202', (string) $orderPickup['total_amount'])->assertStatus(200);
        $this->sendMidtransWebhook($orderPickup['midtrans_order_id'], 'settlement', '200', (string) $orderPickup['total_amount'])->assertStatus(200);
        $this->callJson('PATCH', '/api/v1/admin/orders/' . $orderPickup['id'] . '/status', ['status' => 'ready_for_pickup'], $jwtStaff)->assertStatus(200);
        $this->callJson('POST', '/api/v1/orders/' . $orderPickup['id'] . '/confirm-received', [], $jwtCust)->assertStatus(200);

        $orderCancel = $this->seedPendingOrder((int) $customer['id'], expired: false);
        $this->sendMidtransWebhook($orderCancel['midtrans_order_id'], 'settlement', '200', (string) $orderCancel['total_amount'])->assertStatus(200);
        $this->callJson('POST', '/api/v1/orders/' . $orderCancel['id'] . '/cancel', ['reason' => 'Berubah pikiran mendadak'], $jwtCust)->assertStatus(200);
        $this->callJson('POST', '/api/v1/admin/owner/cancellations/' . $orderCancel['id'] . '/approve', [], $jwtOwner)->assertStatus(200);
        $this->callJson('PATCH', '/api/v1/admin/owner/cancellations/' . $orderCancel['id'] . '/refund', ['refund_status' => 'completed'], $jwtOwner)->assertStatus(200);

        $orderLate = $this->seedPendingOrder((int) $customer['id'], expired: false);
        $this->callJson('POST', '/api/v1/orders/' . $orderLate['id'] . '/cancel', [], $jwtCust)->assertStatus(200);
        $this->sendMidtransWebhook($orderLate['midtrans_order_id'], 'settlement', '200', (string) $orderLate['total_amount'])->assertStatus(200);

        $types = array_column(
            $this->db->table('notifications')->select('type')->where('user_id', (int) $customer['id'])->get()->getResultArray(),
            'type',
        );
        foreach ([
            'payment_failed',
            'order_ready_for_pickup',
            'order_completed',
            'cancellation_approved',
            'refund_completed',
            'late_payment_refund_pending',
        ] as $expectedType) {
            $this->assertContains($expectedType, $types, "Event {$expectedType} harus tercatat di Inbox.");
        }
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function callJson(string $method, string $path, array $payload, string $jwt): TestResponse
    {
        $body = $payload === [] ? '' : json_encode($payload, JSON_THROW_ON_ERROR);

        return $this->withHeaders([
            'Accept'        => 'application/json',
            'Content-Type'  => 'application/json',
            'Authorization' => "Bearer {$jwt}",
        ])->withBody($body)->call($method, $path);
    }

    /**
     * @return array<string, mixed>
     */
    private function seedPendingOrder(int $userId, bool $expired = false, string $method = 'expedition'): array
    {
        $nowUtc     = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql     = $nowUtc->format('Y-m-d H:i:s');
        $expiresSql = ($expired ? $nowUtc->modify('-5 minutes') : $nowUtc->modify('+50 minutes'))
            ->format('Y-m-d H:i:s');

        $this->db->table('categories')->insert([
            'name'        => 'Tanaman Uji',
            'slug'        => 'tanaman-uji-' . uniqid(),
            'description' => 'Kategori uji notifikasi',
            'is_active'   => 1,
            'created_at'  => $nowSql,
            'updated_at'  => $nowSql,
        ]);
        $catId = (int) $this->db->insertID();

        $slug = 'calathea-ornata-' . uniqid();
        $this->db->table('products')->insert([
            'category_id'             => $catId,
            'name'                    => 'Calathea Ornata',
            'slug'                    => $slug,
            'description'             => 'Tanaman uji notifikasi E3-S1a.',
            'price'                   => 95000,
            'stock'                   => 10,
            'weight_grams'            => 1000,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
            'created_at'              => $nowSql,
            'updated_at'              => $nowSql,
        ]);
        $prodId = (int) $this->db->insertID();

        $code   = 'TMJ-NTF-' . random_int(100000, 999999);
        $midOid = $code . '-A1';

        $shippingCost = $method === 'pickup' ? 0 : 15000;
        $packagingFee = $method === 'pickup' ? 0 : 10000;
        $totalAmount  = 95000 + $shippingCost + $packagingFee;

        $this->db->table('orders')->insert([
            'order_code'               => $code,
            'midtrans_order_id'        => $midOid,
            'payment_attempt'          => 1,
            'user_id'                  => $userId,
            'fulfillment_method'       => $method,
            'status'                   => 'pending_payment',
            'payment_status'           => 'unpaid',
            'subtotal'                 => 95000,
            'shipping_cost'            => $shippingCost,
            'protective_packaging_fee' => $packagingFee,
            'discount_amount'          => 0,
            'total_amount'             => $totalAmount,
            'total_weight_grams'       => 1000,
            'expires_at'               => $expiresSql,
            'created_at'               => $nowSql,
            'updated_at'               => $nowSql,
        ]);
        $orderId = (int) $this->db->insertID();

        $this->db->table('order_items')->insert([
            'order_id'                => $orderId,
            'product_id'              => $prodId,
            'product_name'            => 'Calathea Ornata',
            'product_slug'            => $slug,
            'product_image_url'       => null,
            'unit_price'              => 95000,
            'weight_grams'            => 1000,
            'butuh_kemasan_protektif' => 1,
            'packaging_fee_per_unit'  => $packagingFee,
            'quantity'                => 1,
            'line_subtotal'           => 95000,
            'line_packaging_fee'      => $packagingFee,
            'created_at'              => $nowSql,
        ]);

        return [
            'id'                => $orderId,
            'order_code'        => $code,
            'midtrans_order_id' => $midOid,
            'total_amount'      => $totalAmount,
        ];
    }

    private function sendMidtransWebhook(
        string $midtransOrderId,
        string $txStatus,
        string $statusCode,
        string $grossAmount,
    ): TestResponse {
        $sig = hash('sha512', $midtransOrderId . $statusCode . $grossAmount . '.00' . self::WEBHOOK_SERVER_KEY);

        return $this->postJson('/api/v1/webhooks/midtrans', [
            'order_id'           => $midtransOrderId,
            'transaction_status' => $txStatus,
            'status_code'        => $statusCode,
            'gross_amount'       => $grossAmount . '.00',
            'signature_key'      => $sig,
            'fraud_status'       => 'accept',
            'transaction_id'     => 'tx-' . uniqid(),
            'payment_type'       => 'bank_transfer',
        ]);
    }
}
