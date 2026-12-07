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

final class OwnerSalesReportApiTest extends CIUnitTestCase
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
        Services::resetSingle('ownerSalesReportService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('ownerSalesReportService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testRbacRejectsGuestCustomerAndStaffAllowsOwnerWithNoStoreHeaders(): void
    {
        $owner    = $this->createUserFixture(['email' => 'owner_rpt@example.com', 'role' => 'owner']);
        $staff    = $this->createUserFixture(['email' => 'staff_rpt@example.com', 'role' => 'staff']);
        $customer = $this->createUserFixture(['email' => 'cust_rpt@example.com', 'role' => 'customer']);

        // Guest -> 401
        $guestRes = $this->call('get', '/api/v1/admin/owner/reports/sales');
        $guestRes->assertStatus(401);

        // Customer -> 403
        $custToken = $this->issueJwtForUserRow($customer);
        $custRes   = $this->withHeaders(['Authorization' => 'Bearer ' . $custToken])
            ->call('get', '/api/v1/admin/owner/reports/sales');
        $custRes->assertStatus(403);

        // Staff -> 403 (RULE-11)
        $staffToken = $this->issueJwtForUserRow($staff);
        $staffRes   = $this->withHeaders(['Authorization' => 'Bearer ' . $staffToken])
            ->call('get', '/api/v1/admin/owner/reports/sales');
        $staffRes->assertStatus(403);

        // Seed 1 pesanan paid hari ini
        $catId  = (int) (new CategoryModel())->insert(['name' => 'Anggrek', 'slug' => 'anggrek-rpt']);
        $prodId = (int) (new ProductModel())->insert([
            'category_id'             => $catId,
            'name'                    => 'Anggrek Bulan Putih',
            'slug'                    => 'anggrek-bulan-putih',
            'description'             => 'Anggrek segar.',
            'price'                   => 150000,
            'stock'                   => 5,
            'weight_grams'            => 600,
            'butuh_kemasan_protektif' => 1,
            'is_active'               => 1,
        ]);

        $nowUtc = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $nowUtc->format('Y-m-d H:i:s');
        $todayWib = $nowUtc->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d');

        $this->conn->table('orders')->insert([
            'order_code'               => 'TMJ-RPT-001',
            'user_id'                  => (int) $customer['id'],
            'fulfillment_method'       => 'pickup',
            'status'                   => 'completed',
            'payment_status'           => 'paid',
            'subtotal'                 => 150000,
            'shipping_cost'            => 0,
            'protective_packaging_fee' => 0,
            'discount_amount'          => 0,
            'total_amount'             => 150000,
            'total_weight_grams'       => 600,
            'paid_at'                  => $nowSql,
            'expires_at'               => $nowSql,
            'created_at'               => $nowSql,
            'updated_at'               => $nowSql,
        ]);
        $orderId = (int) $this->conn->insertID();
        $this->conn->table('order_items')->insert([
            'order_id'                => $orderId,
            'product_id'              => $prodId,
            'product_name'            => 'Anggrek Bulan Putih',
            'product_slug'            => 'anggrek-bulan-putih',
            'unit_price'              => 150000,
            'weight_grams'            => 600,
            'butuh_kemasan_protektif' => 1,
            'packaging_fee_per_unit'  => 10000,
            'quantity'                => 1,
            'line_subtotal'           => 150000,
            'line_packaging_fee'      => 0,
            'created_at'              => $nowSql,
        ]);

        // Owner -> 200 OK
        $ownerToken = $this->issueJwtForUserRow($owner);
        $ownerRes   = $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->call('get', '/api/v1/admin/owner/reports/sales?period=today');
        $ownerRes->assertStatus(200);
        $cacheControl = (string) $ownerRes->response()->getHeaderLine('Cache-Control');
        $this->assertStringContainsString('no-store', $cacheControl);
        $this->assertStringContainsString('no-cache', $cacheControl);
        $this->assertStringContainsString('must-revalidate', $cacheControl);
        $this->assertStringContainsString('max-age=0', $cacheControl);
        $this->assertSame('no-cache', $ownerRes->response()->getHeaderLine('Pragma'));

        $json = json_decode((string) $ownerRes->getJSON(), true);
        $this->assertSame('success', $json['status']);
        $this->assertSame('today', $json['data']['period']);
        $this->assertSame($todayWib, $json['data']['start_date']);
        $this->assertSame(150000, $json['data']['summary']['total_net_revenue']);
        $this->assertSame(1, $json['data']['summary']['completed_orders_count']);
        $this->assertSame('Anggrek Bulan Putih', $json['data']['top_products'][0]['product_name']);

        // Invalid custom query -> 422
        $badRes = $this->withHeaders(['Authorization' => 'Bearer ' . $ownerToken])
            ->call('get', '/api/v1/admin/owner/reports/sales?period=custom&start_date=2026-12-10&end_date=2026-12-01');
        $badRes->assertStatus(422);
    }
}
