<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Services\Region\RegionService;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use Tests\Support\FakeRegionGateway;

final class RegionServiceTest extends CIUnitTestCase
{
    use DatabaseTestTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    public function testGetProvincesCachesOnMissAndServesFromMysqlOnHitWithRegionId(): void
    {
        $gateway = new FakeRegionGateway();
        // Sisipkan offset ID internal dengan mengosongkan lalu memastikan region_id != PK id
        db_connect()->table('region_cache')->insert([
            'region_type' => 'city',
            'region_id'   => 99999,
            'parent_id'   => 999,
            'name'        => 'DUMMY OFFSET ROW',
            'cached_at'   => date('Y-m-d H:i:s'),
            'created_at'  => date('Y-m-d H:i:s'),
            'updated_at'  => date('Y-m-d H:i:s'),
        ]);

        $service = new RegionService($gateway, db_connect());

        $first = $service->getProvinces();
        $this->assertSame(1, $gateway->provinceCalls);
        $this->assertCount(2, $first);
        $this->assertSame(10, $first[0]['id']);
        $this->assertSame('JAWA TENGAH', $first[0]['name']);

        // Panggilan kedua wajib membaca dari MySQL tanpa memukul gateway
        $second = $service->getProvinces();
        $this->assertSame(1, $gateway->provinceCalls);
        $this->assertSame($first, $second);
    }

    public function testGetCitiesRejectsUnknownProvinceWithoutCallingCitiesGateway(): void
    {
        $gateway = new FakeRegionGateway();
        $service = new RegionService($gateway, db_connect());

        try {
            $service->getCities(999999);
            $this->fail('Province ID fiktif wajib melempar ApiDomainException 422.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
            $this->assertSame('VALIDATION_ERROR', $e->getErrorCode());
            $this->assertArrayHasKey('province_id', $e->getErrors() ?? []);
            $this->assertSame([], $gateway->cityCalls, 'Gateway fetchCities HARAM dipanggil untuk province_id fiktif.');
        }
    }

    public function testGetSubdistrictsRejectsUncachedCityWithoutProvinceIdAndSelfHealsWhenProvinceIdProvided(): void
    {
        $gateway = new FakeRegionGateway();
        $service = new RegionService($gateway, db_connect());

        try {
            $service->getSubdistricts(101);
            $this->fail('City yang belum ada di cache tanpa province_id wajib ditolak 422.');
        } catch (ApiDomainException $e) {
            $this->assertSame(422, $e->getStatusCode());
            $this->assertSame([], $gateway->subdistrictCalls);
        }

        // Dengan province_id opsional, service memulihkan cache kota induk lalu mengambil kecamatan
        $subdistricts = $service->getSubdistricts(101, 10);
        $this->assertSame(1, $gateway->cityCalls[10] ?? 0);
        $this->assertSame(1, $gateway->subdistrictCalls[101] ?? 0);
        $this->assertCount(2, $subdistricts);
        $this->assertSame(1001, $subdistricts[0]['id']);
        $this->assertSame('CILACAP SELATAN', $subdistricts[0]['name']);
    }

    public function testStaleIfErrorReturnsExpiredCacheAndEmptyCacheThrows503(): void
    {
        $gateway = new FakeRegionGateway();
        $service = new RegionService($gateway, db_connect());

        // Kasus 1: cache kosong & gateway gagal -> 503
        $gateway->failProvinces = true;
        try {
            $service->getProvinces();
            $this->fail('Cache kosong saat gateway gagal wajib melempar 503.');
        } catch (ApiDomainException $e) {
            $this->assertSame(503, $e->getStatusCode());
            $this->assertSame('SERVICE_UNAVAILABLE', $e->getErrorCode());
        }

        // Kasus 2: isi cache lalu buat kadaluarsa > 30 hari, kemudian gateway gagal -> stale-if-error
        $gateway->failProvinces = false;
        $initial                = $service->getProvinces();
        $this->assertCount(2, $initial);

        $expiredAt = date('Y-m-d H:i:s', time() - (35 * 86400));
        db_connect()->table('region_cache')
            ->where('region_type', 'province')
            ->update(['cached_at' => $expiredAt]);

        $gateway->failProvinces = true;
        $stale                  = $service->getProvinces();
        $this->assertSame(3, $gateway->provinceCalls);
        $this->assertSame($initial, $stale);
    }

    public function testRefreshRemovesStaleRowsAndVerifyHierarchyValidatesParentChild(): void
    {
        $gateway = new FakeRegionGateway();
        $service = new RegionService($gateway, db_connect());

        $service->getProvinces();
        $this->assertCount(2, db_connect()->table('region_cache')->where('region_type', 'province')->get()->getResultArray());

        // Simulasikan cache kadaluarsa dan gateway hanya mengembalikan 1 provinsi terbaru
        $expiredAt = date('Y-m-d H:i:s', time() - (35 * 86400));
        db_connect()->table('region_cache')
            ->where('region_type', 'province')
            ->update(['cached_at' => $expiredAt]);

        $gateway->provinces = [
            ['id' => 10, 'name' => 'JAWA TENGAH'],
        ];

        $refreshed = $service->getProvinces();
        $this->assertCount(1, $refreshed);
        $this->assertCount(1, db_connect()->table('region_cache')->where('region_type', 'province')->get()->getResultArray());

        // Verifikasi hierarki valid
        $resolved = $service->verifyHierarchy(10, 101, 1001);
        $this->assertSame([
            'province_name'    => 'JAWA TENGAH',
            'city_name'        => 'KAB. CILACAP',
            'subdistrict_name' => 'CILACAP SELATAN',
        ], $resolved);

        // City milik provinsi 10 tidak cocok dengan subdistrict milik city 102
        $this->expectException(ApiDomainException::class);
        $service->verifyHierarchy(10, 101, 1010);
    }
}
