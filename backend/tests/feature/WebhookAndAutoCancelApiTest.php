<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Services\OrderAutoCancelService;
use App\Services\OrderPaymentService;
use App\Services\Payment\MidtransWebhookService;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeMidtransGateway;

final class WebhookAndAutoCancelApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    private const WEBHOOK_SERVER_KEY = 'SB-Mid-server-WEBHOOKTEST2026';

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeMidtransGateway $fakeMidtrans;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->setTestEnv('MIDTRANS_SERVER_KEY', self::WEBHOOK_SERVER_KEY);

        $this->fakeMidtrans = new FakeMidtransGateway();
        Services::injectMock('midtransGateway', $this->fakeMidtrans);
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('midtransWebhookService');
        Services::resetSingle('orderAutoCancelService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('midtransGateway');
        Services::resetSingle('orderPaymentService');
        Services::resetSingle('midtransWebhookService');
        Services::resetSingle('orderAutoCancelService');
        $this->setTestEnv('MIDTRANS_SERVER_KEY', null);
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testWebhookRejectsBadSignature401SpoofedAmount422AndProcessesIdempotentSettlement200(): void
    {
        $customer  = $this->createUserFixture(['role' => 'customer']);
        $hdr       = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId   = $this->seedProduct('Monstera Borsigiana', 120000, 4, 500, 1);
        $order     = $this->createBuyNowPickupOrder($hdr, $plantId, 1);
        $orderCode = (string) $order['order_code'];

        // Signature salah -> 401 INVALID_WEBHOOK_SIGNATURE
        $badSigRes = $this->postJson('/api/v1/webhooks/midtrans', [
            'order_id'           => $orderCode,
            'status_code'        => '200',
            'gross_amount'       => '120000.00',
            'signature_key'      => hash('sha512', 'tampered'),
            'transaction_status' => 'settlement',
            'transaction_id'     => 'tx-bad',
            'payment_type'       => 'qris',
        ]);
        $badSigRes->assertStatus(401);
        $this->assertSame('INVALID_WEBHOOK_SIGNATURE', $this->decodeJsonResponse($badSigRes)['code']);

        // Rate limit webhook POST harus memakai bucket terisolasi 120/60 (bukan 60/60)
        $this->assertSame('120', $badSigRes->response()->getHeaderLine('X-RateLimit-Limit'));

        // Non-POST (GET) ke /webhooks/midtrans tetap terkena bucket global 60/60 dan membalas 404
        $getRes = $this->getJson('/api/v1/webhooks/midtrans');
        $getRes->assertStatus(404);
        $this->assertSame('60', $getRes->response()->getHeaderLine('X-RateLimit-Limit'));

        // Nominal berbeda -> 422 WEBHOOK_AMOUNT_MISMATCH (meskipun signature cocok dengan nominal spoofed)
        $spoofRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode,
            statusCode: '200',
            grossAmount: '1000.00',
            txStatus: 'settlement',
        ));
        $spoofRes->assertStatus(422);
        $this->assertSame('WEBHOOK_AMOUNT_MISMATCH', $this->decodeJsonResponse($spoofRes)['code']);

        // Settlement sah (tanpa JWT header!) -> 200 OK, processing / paid, Cache-Control: no-store
        $payload = $this->signedWebhookPayload(
            orderId: $orderCode,
            statusCode: '200',
            grossAmount: '120000.00',
            txStatus: 'settlement',
            txId: 'tx-wh-100',
            paymentType: 'qris',
        );
        $okRes = $this->postJson('/api/v1/webhooks/midtrans', $payload);
        $okRes->assertStatus(200);
        $this->assertStringContainsString('no-store', strtolower($okRes->response()->getHeaderLine('Cache-Control')));

        $okData = $this->decodeJsonResponse($okRes)['data'];
        $this->assertSame('processing', $okData['status']);
        $this->assertSame('paid', $okData['payment_status']);
        $this->assertSame('tx-wh-100', $this->db->table('orders')->where('id', $order['id'])->get()->getRowArray()['midtrans_transaction_id']);

        // Replay identik ke-2 -> tetap 200 OK idempoten
        $replayRes = $this->postJson('/api/v1/webhooks/midtrans', $payload);
        $replayRes->assertStatus(200);
        $this->assertSame('processing', $this->decodeJsonResponse($replayRes)['data']['status']);
    }

    public function testThreeStageLookupHandlesAttemptHistoryAndProtectsActiveRefundFromOldAttempt(): void
    {
        $customer  = $this->createUserFixture(['role' => 'customer']);
        $hdr       = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId   = $this->seedProduct('Anthurium Warocqueanum', 250000, 3, 700, 1);
        $order     = $this->createBuyNowPickupOrder($hdr, $plantId, 1);
        $orderId   = (int) $order['id'];
        $orderCode = (string) $order['order_code'];

        // Simulasikan order pernah deny 2x dan sekarang berada di attempt 3 (-R3)
        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr)->assertStatus(200);
        Services::orderPaymentService()->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode,
            'transaction_status' => 'deny',
            'transaction_id'     => 'tx-deny-1',
            'payment_type'       => 'credit_card',
        ]);
        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr)->assertStatus(200); // -R2
        Services::orderPaymentService()->applyGatewayTransactionStatus($orderId, [
            'order_id'           => $orderCode . '-R2',
            'transaction_status' => 'deny',
            'transaction_id'     => 'tx-deny-2',
            'payment_type'       => 'credit_card',
        ]);
        $this->postJson("/api/v1/orders/{$orderId}/payment-token", [], $hdr)->assertStatus(200); // -R3 active

        // Webhook attempt -R2 terlambat mengirim expire -> ditemukan lewat tahap-3 lookup (-R2 <= 3) dan diabaikan aman 200 OK
        $oldExpireRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode . '-R2',
            statusCode: '200',
            grossAmount: '250000.00',
            txStatus: 'expire',
            txId: 'tx-exp-r2',
        ));
        $oldExpireRes->assertStatus(200);
        $this->assertSame('pending_payment', $this->decodeJsonResponse($oldExpireRes)['data']['status']);

        // Attempt -R99 (di atas payment_attempt 3) ditolak 404
        $invalidAttemptRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode . '-R99',
            statusCode: '200',
            grossAmount: '250000.00',
            txStatus: 'settlement',
        ));
        $invalidAttemptRes->assertStatus(404);

        // Attempt -R3 lunas
        $paidRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode . '-R3',
            statusCode: '200',
            grossAmount: '250000.00',
            txStatus: 'settlement',
            txId: 'tx-paid-r3',
        ));
        $paidRes->assertStatus(200);
        $this->assertSame('processing', $this->decodeJsonResponse($paidRes)['data']['status']);

        // CRITICAL-1: Refund dari attempt lama (-R1) TIDAK boleh merusak refund_status transaksi aktif (-R3)
        $oldRefundRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode,
            statusCode: '200',
            grossAmount: '250000.00',
            txStatus: 'refund',
            txId: 'tx-old-r1',
        ));
        $oldRefundRes->assertStatus(200);
        $oldRefundData = $this->decodeJsonResponse($oldRefundRes)['data'];
        $this->assertNull($oldRefundData['refund_status']);
        $this->assertSame('tx-paid-r3', $this->db->table('orders')->where('id', $orderId)->get()->getRowArray()['midtrans_transaction_id']);

        // Refund dari attempt aktif -R3 sah memperbarui refund_status='completed'
        $validRefundRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $orderCode . '-R3',
            statusCode: '200',
            grossAmount: '250000.00',
            txStatus: 'refund',
            txId: 'tx-paid-r3',
        ));
        $validRefundRes->assertStatus(200);
        $this->assertSame('completed', $this->decodeJsonResponse($validRefundRes)['data']['refund_status']);
    }

    public function testAutoCancelBatchCancelsExpiredOrdersRestoresStockOnceAndIsolatesErrors(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Philodendron Spiritus', 300000, 10, 500, 1);

        $o1 = $this->createBuyNowPickupOrder($hdr, $plantId, 2); // akan expired +5m
        $o2 = $this->createBuyNowPickupOrder($hdr, $plantId, 3); // akan expired +5m
        $o3 = $this->createBuyNowPickupOrder($hdr, $plantId, 1); // belum expired (diperpanjang +3h)

        // Stok tersisa 4
        $this->assertSame(4, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        $laterUtc = new DateTimeImmutable('+3 hours', new DateTimeZone('UTC'));
        $this->db->table('orders')->where('id', $o3['id'])->update([
            'expires_at' => $laterUtc->format('Y-m-d H:i:s'),
        ]);

        // Simulasikan waktu sekarang +65 menit dari sekarang -> o1 & o2 expired, o3 masih aktif
        $runAtUtc = new DateTimeImmutable('+65 minutes', new DateTimeZone('UTC'));
        $summary  = Services::orderAutoCancelService()->cancelExpiredOrders(100, $runAtUtc);

        $this->assertSame(2, $summary['scanned']);
        $this->assertSame(2, $summary['cancelled']);
        $this->assertSame(0, $summary['skipped']);
        $this->assertSame(0, $summary['failed']);

        // Stok dari o1 (2) + o2 (3) kembali ke 4 + 5 = 9 (o3 masih 1 terkunci!)
        $this->assertSame(9, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Jalankan batch kedua kali -> idempoten (0 scanned, stok tetap 9)
        $second = Services::orderAutoCancelService()->cancelExpiredOrders(100, $runAtUtc);
        $this->assertSame(0, $second['scanned']);
        $this->assertSame(0, $second['cancelled']);
        $this->assertSame(9, (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['stock']);

        // Uji isolasi error pada batch saat salah satu order ID gagal
        $o4 = $this->createBuyNowPickupOrder($hdr, $plantId, 2);
        $failingStub = new class (null, $this->db) extends OrderPaymentService {
            private bool $failedOnce = false;

            public function expireUnpaidOrderWithOutcome(int $orderId, ?DateTimeImmutable $nowUtc = null): array
            {
                if (! $this->failedOnce) {
                    $this->failedOnce = true;

                    throw new \RuntimeException('Simulated transient DB error');
                }

                return parent::expireUnpaidOrderWithOutcome($orderId, $nowUtc);
            }
        };

        $serviceWithErr = new OrderAutoCancelService($failingStub, $this->db);
        $errSummary     = $serviceWithErr->cancelExpiredOrders(100, $laterUtc->modify('+1 minute'));
        $this->assertSame(2, $errSummary['scanned']);
        $this->assertSame(1, $errSummary['cancelled']);
        $this->assertSame(1, $errSummary['failed']);
        $this->assertCount(1, $errSummary['errors']);
        // Salah satu dari o3/o4 tetap berhasil dibatalkan meski item pertama error
        $this->assertNotEmpty($o4);
    }

    public function testWebhookHandlesLatePaymentDoublePaymentValidation400AndUnconfigured503(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];
        $plantId  = $this->seedProduct('Calathea Black Lipstick', 100000, 5, 400, 1);

        // 1. Non-object JSON -> 400 BAD_REQUEST, missing field -> 422 VALIDATION_ERROR
        $this->withHeaders(['Accept' => 'application/json', 'Content-Type' => 'application/json'])
            ->withBody('[]')
            ->call('POST', '/api/v1/webhooks/midtrans')
            ->assertStatus(400);
        $this->postJson('/api/v1/webhooks/midtrans', ['order_id' => 'TMJ-X'])
            ->assertStatus(422);

        // 2. Late payment via HTTP webhook (order sudah auto-cancelled -> settlement menandai refund_status=pending)
        $order1     = $this->createBuyNowPickupOrder($hdr, $plantId, 1);
        $order1Id   = (int) $order1['id'];
        $order1Code = (string) $order1['order_code'];
        Services::orderPaymentService()->expireUnpaidOrderAtomically(
            $order1Id,
            new DateTimeImmutable('+2 hours', new DateTimeZone('UTC')),
        );

        $lateRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $order1Code,
            statusCode: '200',
            grossAmount: '100000.00',
            txStatus: 'settlement',
            txId: 'tx-late-http',
        ));
        $lateRes->assertStatus(200);
        $lateData = $this->decodeJsonResponse($lateRes)['data'];
        $this->assertSame('cancelled', $lateData['status']);
        $this->assertSame('paid', $lateData['payment_status']);
        $this->assertSame('pending', $lateData['refund_status']);

        // 3. Double payment lintas attempt (-R2 sudah lunas, lalu -R1 terlambat settlement -> status & midtrans_order_id aktif tetap utuh)
        $order2     = $this->createBuyNowPickupOrder($hdr, $plantId, 1);
        $order2Id   = (int) $order2['id'];
        $order2Code = (string) $order2['order_code'];
        $this->postJson("/api/v1/orders/{$order2Id}/payment-token", [], $hdr)->assertStatus(200);
        Services::orderPaymentService()->applyGatewayTransactionStatus($order2Id, [
            'order_id'           => $order2Code,
            'transaction_status' => 'deny',
            'transaction_id'     => 'tx-deny-dp',
            'payment_type'       => 'credit_card',
        ]);
        $this->postJson("/api/v1/orders/{$order2Id}/payment-token", [], $hdr)->assertStatus(200); // -R2
        $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $order2Code . '-R2',
            statusCode: '200',
            grossAmount: '100000.00',
            txStatus: 'settlement',
            txId: 'tx-dp-r2',
        ))->assertStatus(200);

        $doublePayRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $order2Code,
            statusCode: '200',
            grossAmount: '100000.00',
            txStatus: 'settlement',
            txId: 'tx-dp-r1',
        ));
        $doublePayRes->assertStatus(200);
        $doublePayData = $this->decodeJsonResponse($doublePayRes)['data'];
        $this->assertSame($order2Code . '-R2', $doublePayData['midtrans_order_id']);
        $this->assertSame('tx-dp-r2', $this->db->table('orders')->where('id', $order2Id)->get()->getRowArray()['midtrans_transaction_id']);

        // 4. 503 WEBHOOK_UNCONFIGURED saat server key placeholder
        $this->setTestEnv('MIDTRANS_SERVER_KEY', 'SB-Mid-server-REPLACE_ME');
        Services::resetSingle('midtransWebhookService');
        $unconfiguredRes = $this->postJson('/api/v1/webhooks/midtrans', $this->signedWebhookPayload(
            orderId: $order2Code,
            statusCode: '200',
            grossAmount: '100000.00',
            txStatus: 'settlement',
        ));
        $unconfiguredRes->assertStatus(503);
    }

    public function testAutoCancelCliCommandSupportsBothLimitSyntaxesAndRejectsInvalidLimit(): void
    {
        \CodeIgniter\Test\Filters\CITestStreamFilter::registration();
        \CodeIgniter\Test\Filters\CITestStreamFilter::addOutputFilter();
        \CodeIgniter\Test\Filters\CITestStreamFilter::addErrorFilter();

        try {
            $cmd = new \App\Commands\AutoCancelExpiredOrders(
                Services::logger(),
                Services::commands(),
            );

            $exitEq = $cmd->run(['limit=25' => null]);
            $this->assertSame(EXIT_SUCCESS, $exitEq);

            $exitSpace = $cmd->run(['limit' => '15']);
            $this->assertSame(EXIT_SUCCESS, $exitSpace);

            $exitBool = $cmd->run(['limit' => true]);
            $this->assertSame(EXIT_ERROR, $exitBool);

            $exitOverflow = $cmd->run(['limit=501' => null]);
            $this->assertSame(EXIT_ERROR, $exitOverflow);

            $this->assertStringContainsString('Auto-cancel selesai:', \CodeIgniter\Test\Filters\CITestStreamFilter::$buffer);
        } finally {
            \CodeIgniter\Test\Filters\CITestStreamFilter::removeOutputFilter();
            \CodeIgniter\Test\Filters\CITestStreamFilter::removeErrorFilter();
        }
    }

    /**
     * @return array<string, mixed>
     */
    private function signedWebhookPayload(
        string $orderId,
        string $statusCode,
        string $grossAmount,
        string $txStatus,
        string $txId = 'tx-default',
        string $paymentType = 'qris',
        string $fraudStatus = 'accept',
    ): array {
        return [
            'order_id'           => $orderId,
            'status_code'        => $statusCode,
            'gross_amount'       => $grossAmount,
            'signature_key'      => hash('sha512', $orderId . $statusCode . $grossAmount . self::WEBHOOK_SERVER_KEY),
            'transaction_status' => $txStatus,
            'transaction_id'     => $txId,
            'payment_type'       => $paymentType,
            'fraud_status'       => $fraudStatus,
        ];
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
}
