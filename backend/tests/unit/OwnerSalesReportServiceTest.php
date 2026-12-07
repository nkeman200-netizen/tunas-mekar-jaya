<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Models\CategoryModel;
use App\Models\ProductModel;
use App\Services\Report\OwnerSalesReportService;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use Config\Database;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;

final class OwnerSalesReportServiceTest extends CIUnitTestCase
{
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    /** @var BaseConnection<object, object> */
    private BaseConnection $conn;
    private OwnerSalesReportService $service;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->conn    = Database::connect($this->DBGroup);
        $this->service = new OwnerSalesReportService($this->conn);
    }

    protected function tearDown(): void
    {
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testValidationRejectsArrayMalformedDatesAndRangesOver90Days(): void
    {
        $now = new DateTimeImmutable('2026-12-07T08:00:00Z');

        $invalidQueries = [
            ['period' => ['30d']],
            ['period' => 'yearly'],
            ['period' => 'today', 'start_date' => '2026-12-07'],
            ['period' => 'custom'],
            ['period' => 'custom', 'start_date' => '2026-12-7', 'end_date' => '2026-12-07'],
            ['period' => 'custom', 'start_date' => '2026-02-30', 'end_date' => '2026-03-02'],
            ['period' => 'custom', 'start_date' => '2026-12-08', 'end_date' => '2026-12-07'],
            // 91 hari inklusif (2026-09-08 s.d. 2026-12-07 = diff 90 hari + 1 = 91 hari)
            ['period' => 'custom', 'start_date' => '2026-09-08', 'end_date' => '2026-12-07'],
        ];

        foreach ($invalidQueries as $q) {
            try {
                $this->service->getSalesReport($q, $now);
                $this->fail('Expected ApiDomainException 422 for query: ' . json_encode($q));
            } catch (ApiDomainException $e) {
                $this->assertSame(422, $e->getStatusCode());
            }
        }
    }

    public function testWibBoundaryPartitionAndTopProductsAggregation(): void
    {
        $customer = $this->createUserFixture(['email' => 'cust_rep@example.com', 'role' => 'customer']);
        $custId   = (int) $customer['id'];

        $catId = (int) (new CategoryModel())->insert([
            'name' => 'Tanaman Daun',
            'slug' => 'tanaman-daun-rep',
        ]);
        $prodModel = new ProductModel();
        $prodA = (int) $prodModel->insert([
            'category_id'             => $catId,
            'name'                    => 'Monstera Variegata Edisi Baru',
            'slug'                    => 'monstera-variegata-baru',
            'description'             => 'Tanaman hias koleksi.',
            'price'                   => 100000,
            'stock'                   => 10,
            'weight_grams'            => 700,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);
        $prodB = (int) $prodModel->insert([
            'category_id'             => $catId,
            'name'                    => 'Pupuk NPK Daun',
            'slug'                    => 'pupuk-npk-daun',
            'description'             => 'Pupuk pelengkap.',
            'price'                   => 50000,
            'stock'                   => 20,
            'weight_grams'            => 500,
            'butuh_kemasan_protektif' => 0,
            'is_active'               => 1,
        ]);

        // 1) Tepat sebelum tengah malam WIB (2026-12-06 16:59:59 UTC = 23:59:59 WIB 2026-12-06) -> TIDAK masuk today 2026-12-07
        $this->insertOrder($custId, 'ORD-YESTERDAY', [
            'status'         => 'completed',
            'payment_status' => 'paid',
            'subtotal'       => 100000,
            'total_amount'   => 100000,
            'paid_at'        => '2026-12-06 16:59:59',
            'created_at'     => '2026-12-06 16:50:00',
        ], [
            ['product_id' => $prodA, 'product_name' => 'Nama Lama', 'product_slug' => 'nama-lama', 'qty' => 1, 'unit_price' => 100000, 'line_subtotal' => 100000],
        ]);

        // 2) Tepat tengah malam WIB (2026-12-06 17:00:00 UTC = 00:00:00 WIB 2026-12-07) -> MASUK today 2026-12-07 (completed, pickup, pakai voucher)
        $this->insertOrder($custId, 'ORD-TODAY-NET-1', [
            'fulfillment_method'       => 'pickup',
            'status'                   => 'completed',
            'payment_status'           => 'paid',
            'subtotal'                 => 200000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 20000,
            'total_amount'             => 180000,
            'paid_at'                  => '2026-12-06 17:00:00',
            'created_at'               => '2026-12-06 16:55:00',
        ], [
            // Snapshot lama yang berbeda dari p.name saat ini -> tetap harus digabung ke prodA!
            ['product_id' => $prodA, 'product_name' => 'Monstera Nama Lama', 'product_slug' => 'monstera-lama', 'qty' => 2, 'unit_price' => 100000, 'line_subtotal' => 200000],
        ]);

        // 3) Hari ini WIB, paid_at NULL fallback created_at -> processing, expedition
        $this->insertOrder($custId, 'ORD-TODAY-NET-2', [
            'fulfillment_method'       => 'expedition',
            'status'                   => 'processing',
            'payment_status'           => 'paid',
            'subtotal'                 => 150000,
            'shipping_cost'            => 15000,
            'protective_packaging_fee' => 10000,
            'discount_amount'          => 0,
            'total_amount'             => 175000,
            'paid_at'                  => null,
            'created_at'               => '2026-12-07 03:00:00',
        ], [
            ['product_id' => $prodA, 'product_name' => 'Monstera Variegata Edisi Baru', 'product_slug' => 'monstera-variegata-baru', 'qty' => 1, 'unit_price' => 100000, 'line_subtotal' => 100000],
            ['product_id' => $prodB, 'product_name' => 'Pupuk NPK Daun', 'product_slug' => 'pupuk-npk-daun', 'qty' => 1, 'unit_price' => 50000, 'line_subtotal' => 50000],
        ]);

        // 4) Cancel requested (paid, tidak masuk net & tidak masuk refunded)
        $this->insertOrder($custId, 'ORD-CANCEL-REQ', [
            'status'         => 'cancel_requested',
            'payment_status' => 'paid',
            'subtotal'       => 50000,
            'total_amount'   => 60000,
            'paid_at'        => '2026-12-07 04:00:00',
            'created_at'     => '2026-12-07 03:50:00',
        ]);

        // 5) Cancelled + refund pending
        $this->insertOrder($custId, 'ORD-REFUND-PEND', [
            'status'         => 'cancelled',
            'payment_status' => 'paid',
            'refund_status'  => 'pending',
            'subtotal'       => 80000,
            'total_amount'   => 90000,
            'paid_at'        => '2026-12-07 05:00:00',
            'created_at'     => '2026-12-07 04:50:00',
        ]);

        // 6) Webhook refund langsung dari Midtrans (`status` tetap completed tapi `refund_status` = 'completed')
        $this->insertOrder($custId, 'ORD-WEBHOOK-REFUND', [
            'status'         => 'completed',
            'payment_status' => 'paid',
            'refund_status'  => 'completed',
            'subtotal'       => 100000,
            'total_amount'   => 110000,
            'paid_at'        => '2026-12-07 06:00:00',
            'created_at'     => '2026-12-07 05:50:00',
        ]);

        // 7) Unpaid -> harus diabaikan total
        $this->insertOrder($custId, 'ORD-UNPAID', [
            'status'         => 'pending_payment',
            'payment_status' => 'unpaid',
            'subtotal'       => 500000,
            'total_amount'   => 500000,
            'paid_at'        => null,
            'created_at'     => '2026-12-07 06:30:00',
        ]);

        $nowUtc = new DateTimeImmutable('2026-12-07T08:00:00Z'); // 15:00 WIB
        $todayReport = $this->service->getSalesReport(['period' => 'today'], $nowUtc);

        $this->assertSame('today', $todayReport['period']);
        $this->assertSame('2026-12-07', $todayReport['start_date']);
        $this->assertSame('2026-12-07', $todayReport['end_date']);
        $this->assertSame('Asia/Jakarta', $todayReport['timezone']);

        $s = $todayReport['summary'];
        $this->assertSame(5, $s['paid_orders_count']);
        $this->assertSame(2, $s['net_orders_count']);
        $this->assertSame(1, $s['completed_orders_count']);
        $this->assertSame(1, $s['in_progress_orders_count']);
        $this->assertSame(1, $s['cancel_requested_orders_count']);
        $this->assertSame(2, $s['cancelled_or_refunded_orders_count']);

        $this->assertSame(355000, $s['total_net_revenue']); // 180k + 175k
        $this->assertSame(60000, $s['cancel_requested_amount']);
        $this->assertSame(200000, $s['refunded_or_cancelled_amount']); // 90k + 110k
        $this->assertSame(90000, $s['pending_refund_amount']);
        $this->assertSame(110000, $s['completed_refund_amount']);
        $this->assertSame(615000, $s['total_gross_revenue']); // 355k + 60k + 200k
        $this->assertSame(177500, $s['average_order_value']); // intdiv(355000, 2)

        $this->assertSame(350000, $s['total_product_subtotal']);
        $this->assertSame(15000, $s['total_shipping_cost']);
        $this->assertSame(10000, $s['total_protective_packaging_fee']);
        $this->assertSame(20000, $s['total_voucher_discount']);
        $this->assertSame(1, $s['expedition_orders_count']);
        $this->assertSame(1, $s['pickup_orders_count']);

        // Top products tergabung oleh product_id walau snapshot nama berubah
        $this->assertCount(2, $todayReport['top_products']);
        $this->assertSame($prodA, $todayReport['top_products'][0]['product_id']);
        $this->assertSame('Monstera Variegata Edisi Baru', $todayReport['top_products'][0]['product_name']);
        $this->assertSame(3, $todayReport['top_products'][0]['total_quantity']);
        $this->assertSame(300000, $todayReport['top_products'][0]['total_revenue']);
        $this->assertSame(2, $todayReport['top_products'][0]['orders_count']);

        // Daily breakdown 7d punya 7 entri kronologis, 2026-12-06 = 100k, 2026-12-07 = 355k
        $weekReport = $this->service->getSalesReport(['period' => '7d'], $nowUtc);
        $this->assertCount(7, $weekReport['daily_breakdown']);
        $this->assertSame('2026-12-01', $weekReport['daily_breakdown'][0]['date']);
        $this->assertSame(0, $weekReport['daily_breakdown'][0]['net_revenue']);
        $this->assertSame('2026-12-06', $weekReport['daily_breakdown'][5]['date']);
        $this->assertSame(100000, $weekReport['daily_breakdown'][5]['net_revenue']);
        $this->assertSame('2026-12-07', $weekReport['daily_breakdown'][6]['date']);
        $this->assertSame(355000, $weekReport['daily_breakdown'][6]['net_revenue']);

        // Empty period -> average_order_value = 0 (no DivisionByZeroError)
        $emptyReport = $this->service->getSalesReport([
            'period'     => 'custom',
            'start_date' => '2026-10-01',
            'end_date'   => '2026-10-03',
        ], $nowUtc);
        $this->assertSame(0, $emptyReport['summary']['average_order_value']);
        $this->assertCount(3, $emptyReport['daily_breakdown']);

        // Default tanpa period -> 30d inklusif
        $defaultReport = $this->service->getSalesReport([], $nowUtc);
        $this->assertSame('30d', $defaultReport['period']);
        $this->assertCount(30, $defaultReport['daily_breakdown']);

        // Preset month -> MTD (2026-12-01..2026-12-07)
        $monthReport = $this->service->getSalesReport(['period' => 'month'], $nowUtc);
        $this->assertSame('2026-12-01', $monthReport['start_date']);
        $this->assertSame('2026-12-07', $monthReport['end_date']);
        $this->assertCount(7, $monthReport['daily_breakdown']);

        // Batas maksimal tepat 90 hari inklusif (2026-09-09..2026-12-07) harus sukses
        $maxCustom = $this->service->getSalesReport([
            'period'     => 'custom',
            'start_date' => '2026-09-09',
            'end_date'   => '2026-12-07',
        ], $nowUtc);
        $this->assertCount(90, $maxCustom['daily_breakdown']);

        // Soft-deleted product historis tetap masuk top_products & batas limit 5 produk
        $prodModel->delete($prodB);
        for ($i = 1; $i <= 5; $i++) {
            $extraId = (int) $prodModel->insert([
                'category_id'             => $catId,
                'name'                    => 'Extra Tanaman ' . $i,
                'slug'                    => 'extra-tanaman-' . $i,
                'description'             => 'Produk uji limit top 5.',
                'price'                   => 20000,
                'stock'                   => 50,
                'weight_grams'            => 300,
                'butuh_kemasan_protektif' => 0,
                'is_active'               => 1,
            ]);
            $this->insertOrder($custId, 'ORD-TOP-' . $i, [
                'status'       => 'completed',
                'subtotal'     => 20000,
                'total_amount' => 20000,
                'paid_at'      => '2026-12-07 07:00:00',
            ], [
                [
                    'product_id'    => $extraId,
                    'product_name'  => 'Extra Tanaman ' . $i,
                    'product_slug'  => 'extra-tanaman-' . $i,
                    'qty'           => ($i === 1 ? 4 : 1),
                    'unit_price'    => 20000,
                    'line_subtotal' => ($i === 1 ? 80000 : 20000),
                ],
            ]);
        }

        $limitedTop = $this->service->getSalesReport(['period' => 'today'], $nowUtc);
        $this->assertCount(5, $limitedTop['top_products']);
        $this->assertSame('Extra Tanaman 1', $limitedTop['top_products'][0]['product_name']);
        $topIds = array_column($limitedTop['top_products'], 'product_id');
        $this->assertContains($prodB, $topIds);
    }

    /**
     * @param array<string, mixed> $overrides
     * @param array<int, array<string, mixed>> $items
     */
    private function insertOrder(int $userId, string $code, array $overrides, array $items = []): int
    {
        $data = array_merge([
            'order_code'               => $code,
            'user_id'                  => $userId,
            'fulfillment_method'       => 'expedition',
            'status'                   => 'completed',
            'payment_status'           => 'paid',
            'refund_status'            => null,
            'subtotal'                 => 100000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 0,
            'total_amount'             => 100000,
            'total_weight_grams'       => 500,
            'expires_at'               => '2026-12-08 00:00:00',
            'created_at'               => '2026-12-07 01:00:00',
            'updated_at'               => '2026-12-07 01:00:00',
        ], $overrides);

        $this->conn->table('orders')->insert($data);
        $orderId = (int) $this->conn->insertID();

        foreach ($items as $item) {
            $this->conn->table('order_items')->insert([
                'order_id'                => $orderId,
                'product_id'              => $item['product_id'],
                'product_name'            => $item['product_name'],
                'product_slug'            => $item['product_slug'],
                'unit_price'              => $item['unit_price'],
                'weight_grams'            => 500,
                'butuh_kemasan_protektif' => 0,
                'packaging_fee_per_unit'  => 0,
                'quantity'                => $item['qty'],
                'line_subtotal'           => $item['line_subtotal'],
                'line_packaging_fee'      => 0,
                'created_at'              => '2026-12-07 01:00:00',
            ]);
        }

        return $orderId;
    }
}
