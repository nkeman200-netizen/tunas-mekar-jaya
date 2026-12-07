<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Services\Voucher\VoucherService;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use Config\Database;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Tests\Support\AuthTestFixtureTrait;

final class VoucherServiceTest extends CIUnitTestCase
{
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    /** @var BaseConnection<object, object> */
    private BaseConnection $conn;
    private VoucherService $service;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
        $this->conn    = Database::connect($this->DBGroup);
        $this->service = new VoucherService($this->conn);
    }

    protected function tearDown(): void
    {
        Services::resetSingle('voucherService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testCalculateDiscountExactIntegerAndMidtransGuard(): void
    {
        // Persentase 15% dari 33333 -> intdiv(33333 * 15, 100) = 4999 (tanpa IEEE-754 drift)
        $pctVoucher = [
            'discount_type'       => 'percentage',
            'discount_value'      => 15,
            'max_discount_amount' => null,
            'min_purchase'        => 0,
        ];
        $this->assertSame(4999, $this->service->calculateDiscount($pctVoucher, 33333, 0));

        // Terkena cap max_discount_amount
        $cappedVoucher = [
            'discount_type'       => 'percentage',
            'discount_value'      => 50,
            'max_discount_amount' => 25000,
            'min_purchase'        => 0,
        ];
        $this->assertSame(25000, $this->service->calculateDiscount($cappedVoucher, 100000, 0));

        // Fixed melebihi subtotal saat pickup (ongkir + kemasan = 0) -> dijaga total_amount >= 1
        $fixedBig = [
            'discount_type'       => 'fixed',
            'discount_value'      => 50000,
            'max_discount_amount' => null,
            'min_purchase'        => 0,
        ];
        $this->assertSame(29999, $this->service->calculateDiscount($fixedBig, 30000, 0));

        // Saat ongkir > 0, diskon bisa full 30000 (karena total_amount masih >= ongkir)
        $this->assertSame(30000, $this->service->calculateDiscount($fixedBig, 30000, 15000));
    }

    public function testOwnerCrudValidationTimezoneUtcAndImmutability(): void
    {
        $owner   = $this->createUserFixture(['email' => 'owner_v@example.com', 'role' => 'owner']);
        $ownerId = (int) $owner['id'];

        // Tolak max_discount_amount pada tipe fixed
        try {
            $this->service->createVoucher($ownerId, [
                'code'                => 'FIXED10',
                'name'                => 'Potongan Tetap',
                'discount_type'       => 'fixed',
                'discount_value'      => 10000,
                'max_discount_amount' => 15000,
                'min_purchase'        => 50000,
                'quota'               => 10,
                'starts_at'           => '2026-12-01T00:00:00+07:00',
                'expires_at'          => '2026-12-31T23:59:59+07:00',
            ]);
            $this->fail('Seharusnya menolak max_discount_amount pada voucher fixed.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }

        // Tolak tanggal kalender invalid (2026-02-30)
        try {
            $this->service->createVoucher($ownerId, [
                'code'           => 'FEB30',
                'name'           => 'Promo Invalid Tanggal',
                'discount_type'  => 'fixed',
                'discount_value' => 5000,
                'min_purchase'   => 0,
                'quota'          => 5,
                'starts_at'      => '2026-02-01T00:00:00Z',
                'expires_at'     => '2026-02-30T00:00:00Z',
            ]);
            $this->fail('Seharusnya menolak tanggal kalender 2026-02-30.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }

        // Sukses create dengan konversi +07:00 ke UTC & uppercase code
        $created = $this->service->createVoucher($ownerId, [
            'code'                => 'panen_wib10',
            'name'                => 'Diskon Panen WIB',
            'discount_type'       => 'percentage',
            'discount_value'      => 10,
            'max_discount_amount' => 20000,
            'min_purchase'        => 50000,
            'quota'               => 5,
            'starts_at'           => '2026-12-01T07:00:00+07:00',
            'expires_at'          => '2026-12-31T07:00:00+07:00',
        ]);

        // Tolak duplikat kode (409 VOUCHER_CODE_EXISTS)
        try {
            $this->service->createVoucher($ownerId, [
                'code'           => 'PANEN_WIB10',
                'name'           => 'Duplikat',
                'discount_type'  => 'fixed',
                'discount_value' => 10000,
                'min_purchase'   => 0,
                'quota'          => 5,
                'starts_at'      => '2026-12-01T00:00:00Z',
                'expires_at'     => '2026-12-31T00:00:00Z',
            ]);
            $this->fail('Seharusnya menolak kode duplikat.');
        } catch (ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('VOUCHER_CODE_EXISTS', $e->getErrorCode());
        }

        $this->assertSame('PANEN_WIB10', $created['code']);
        $this->assertSame('2026-12-01T00:00:00+00:00', $created['starts_at']);
        $this->assertSame('2026-12-31T00:00:00+00:00', $created['expires_at']);

        // Simulasikan voucher sudah terpakai 2x di DB
        $this->conn->table('vouchers')->where('id', $created['id'])->update(['used_count' => 2]);

        // Tolak quota < used_count saat update
        try {
            $this->service->updateVoucher((int) $created['id'], [
                'code'           => 'PANEN_WIB10',
                'name'           => 'Diskon Panen WIB',
                'discount_type'  => 'percentage',
                'discount_value' => 10,
                'min_purchase'   => 50000,
                'quota'          => 1,
                'starts_at'      => '2026-12-01T00:00:00+00:00',
                'expires_at'     => '2026-12-31T00:00:00+00:00',
            ]);
            $this->fail('Seharusnya menolak penurunan quota di bawah used_count.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }

        // Tolak ubah code saat used_count > 0
        try {
            $this->service->updateVoucher((int) $created['id'], [
                'code'           => 'GANTI_KODE',
                'name'           => 'Diskon Panen WIB',
                'discount_type'  => 'percentage',
                'discount_value' => 10,
                'min_purchase'   => 50000,
                'quota'          => 10,
                'starts_at'      => '2026-12-01T00:00:00+00:00',
                'expires_at'     => '2026-12-31T00:00:00+00:00',
            ]);
            $this->fail('Seharusnya menolak mutasi code voucher yang sudah terpakai.');
        } catch (ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('VOUCHER_CODE_IMMUTABLE', $e->getErrorCode());
        }
    }

    public function testReserveVoucherRejectsExpiredExhaustedAndMinPurchase(): void
    {
        $owner = $this->createUserFixture(['email' => 'owner_res@example.com', 'role' => 'owner']);
        $now   = new DateTimeImmutable('2026-12-07T08:00:00+00:00', new DateTimeZone('UTC'));

        $this->service->createVoucher((int) $owner['id'], [
            'code'           => 'MIN100K',
            'name'           => 'Min 100K',
            'discount_type'  => 'fixed',
            'discount_value' => 15000,
            'min_purchase'   => 100000,
            'quota'          => 1,
            'starts_at'      => $now->modify('-1 day')->format(DATE_ATOM),
            'expires_at'     => $now->modify('+1 day')->format(DATE_ATOM),
        ]);

        // Min purchase tidak terpenuhi
        try {
            $this->service->reserveVoucherForLockedOrder('MIN100K', 80000, 10000, $now);
            $this->fail('Seharusnya menolak min_purchase tidak terpenuhi.');
        } catch (ApiDomainException $e) {
            $this->assertSame('VOUCHER_MIN_PURCHASE_NOT_MET', $e->getErrorCode());
        }

        // Sukses pakai 1/1 kuota
        $reserved = $this->service->reserveVoucherForLockedOrder('MIN100K', 120000, 0, $now);
        $this->assertSame(15000, $reserved['discount_amount']);
        $this->assertSame('MIN100K', $reserved['code']);

        // Pemakaian kedua gagal karena kuota habis
        try {
            $this->service->reserveVoucherForLockedOrder('MIN100K', 120000, 0, $now);
            $this->fail('Seharusnya menolak kuota habis.');
        } catch (ApiDomainException $e) {
            $this->assertSame(409, $e->getStatusCode());
            $this->assertSame('VOUCHER_QUOTA_EXHAUSTED', $e->getErrorCode());
        }

        // Nonaktif -> VOUCHER_INACTIVE (422)
        $inactive = $this->service->createVoucher((int) $owner['id'], [
            'code'           => 'MATI10',
            'name'           => 'Nonaktif',
            'discount_type'  => 'fixed',
            'discount_value' => 10000,
            'min_purchase'   => 0,
            'quota'          => 5,
            'starts_at'      => $now->modify('-1 day')->format(DATE_ATOM),
            'expires_at'     => $now->modify('+1 day')->format(DATE_ATOM),
            'is_active'      => false,
        ]);
        try {
            $this->service->validateForCheckout($inactive['code'], 50000, 0, $now);
            $this->fail('Seharusnya menolak voucher nonaktif.');
        } catch (ApiDomainException $e) {
            $this->assertSame('VOUCHER_INACTIVE', $e->getErrorCode());
        }

        // Belum dimulai -> VOUCHER_NOT_STARTED (422)
        $this->service->createVoucher((int) $owner['id'], [
            'code'           => 'FUTURE10',
            'name'           => 'Masa Depan',
            'discount_type'  => 'fixed',
            'discount_value' => 10000,
            'min_purchase'   => 0,
            'quota'          => 5,
            'starts_at'      => $now->modify('+2 days')->format(DATE_ATOM),
            'expires_at'     => $now->modify('+5 days')->format(DATE_ATOM),
        ]);
        try {
            $this->service->validateForCheckout('FUTURE10', 50000, 0, $now);
            $this->fail('Seharusnya menolak voucher belum mulai.');
        } catch (ApiDomainException $e) {
            $this->assertSame('VOUCHER_NOT_STARTED', $e->getErrorCode());
        }

        // Kedaluwarsa -> VOUCHER_EXPIRED (422)
        $this->service->createVoucher((int) $owner['id'], [
            'code'           => 'OLD10',
            'name'           => 'Kedaluwarsa',
            'discount_type'  => 'fixed',
            'discount_value' => 10000,
            'min_purchase'   => 0,
            'quota'          => 5,
            'starts_at'      => $now->modify('-5 days')->format(DATE_ATOM),
            'expires_at'     => $now->modify('-1 hour')->format(DATE_ATOM),
        ]);
        try {
            $this->service->validateForCheckout('OLD10', 50000, 0, $now);
            $this->fail('Seharusnya menolak voucher kedaluwarsa.');
        } catch (ApiDomainException $e) {
            $this->assertSame('VOUCHER_EXPIRED', $e->getErrorCode());
        }
    }
}
