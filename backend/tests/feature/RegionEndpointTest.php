<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeRegionGateway;

final class RegionEndpointTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeRegionGateway $fakeGateway;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();

        $this->fakeGateway = new FakeRegionGateway();
        Services::injectMock('regionGateway', $this->fakeGateway);
        Services::resetSingle('regionService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('regionGateway');
        Services::resetSingle('regionService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testRegionEndpointsRequireAuthAndAllowCustomerStaffOwner(): void
    {
        $this->getJson('/api/v1/regions/provinces')->assertStatus(401);
        $this->getJson('/api/v1/regions/cities?province_id=10')->assertStatus(401);
        $this->getJson('/api/v1/regions/subdistricts?city_id=101')->assertStatus(401);

        foreach (['customer', 'staff', 'owner'] as $role) {
            $user = $this->createUserFixture(['role' => $role]);
            $jwt  = $this->issueJwtForUserRow($user);

            $res = $this->getJson('/api/v1/regions/provinces', [
                'Authorization' => 'Bearer ' . $jwt,
            ]);
            $res->assertStatus(200);
            $json = $this->decodeJsonResponse($res);
            $this->assertSame('/api/v1/regions/provinces', $json['links']['self']);
            $this->assertSame(10, $json['data'][0]['id']);
        }

        // Cache hit: dari 3 request berturut-turut, gateway hanya terpanggil 1 kali
        $this->assertSame(1, $this->fakeGateway->provinceCalls);
    }

    public function testCascadingRegionsAndSubdistrictColdCacheSelfHealing(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $jwt      = $this->issueJwtForUserRow($customer);

        // Cold cache + province_id opsional -> self-healing mengisi provinces & cities sebelum subdistricts
        $subRes = $this->getJson('/api/v1/regions/subdistricts?city_id=101&province_id=10', [
            'Authorization' => 'Bearer ' . $jwt,
        ]);

        $subRes->assertStatus(200);
        $subJson = $this->decodeJsonResponse($subRes);
        $this->assertCount(2, $subJson['data']);
        $this->assertSame(1001, $subJson['data'][0]['id']);
        $this->assertSame('CILACAP SELATAN', $subJson['data'][0]['name']);

        // Panggil cities -> sudah ter-cache tanpa hit gateway kedua
        $cityRes = $this->getJson('/api/v1/regions/cities?province_id=10', [
            'Authorization' => 'Bearer ' . $jwt,
        ]);
        $cityRes->assertStatus(200);
        $this->assertSame(1, $this->fakeGateway->cityCalls[10] ?? 0);
    }

    public function testRegionEndpointsRejectInvalidQueryAndPreventCachePenetration(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $jwt      = $this->issueJwtForUserRow($customer);

        foreach ([
            '/api/v1/regions/cities',
            '/api/v1/regions/cities?province_id=abc',
            '/api/v1/regions/cities?province_id=0',
            '/api/v1/regions/cities?province_id=-5',
            '/api/v1/regions/cities?province_id=999999',
            '/api/v1/regions/subdistricts',
            '/api/v1/regions/subdistricts?city_id=xyz',
            '/api/v1/regions/subdistricts?city_id=0',
            '/api/v1/regions/subdistricts?city_id=888888',
        ] as $invalidPath) {
            $res = $this->getJson($invalidPath, ['Authorization' => 'Bearer ' . $jwt]);
            $res->assertStatus(422);
            $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($res)['code']);
        }

        $this->assertSame([], $this->fakeGateway->cityCalls);
        $this->assertSame([], $this->fakeGateway->subdistrictCalls);
    }

    public function testRegionEndpointsServeStaleCacheOnGatewayErrorAndReturn503WhenEmpty(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $jwt      = $this->issueJwtForUserRow($customer);

        $this->fakeGateway->failProvinces = true;
        $emptyError                       = $this->getJson('/api/v1/regions/provinces', [
            'Authorization' => 'Bearer ' . $jwt,
        ]);
        $emptyError->assertStatus(503);
        $this->assertSame('SERVICE_UNAVAILABLE', $this->decodeJsonResponse($emptyError)['code']);

        // Isi cache lalu buat kadaluarsa
        $this->fakeGateway->failProvinces = false;
        $this->getJson('/api/v1/regions/provinces', ['Authorization' => 'Bearer ' . $jwt])->assertStatus(200);

        db_connect()->table('region_cache')
            ->where('region_type', 'province')
            ->update(['cached_at' => date('Y-m-d H:i:s', time() - (40 * 86400))]);

        $this->fakeGateway->failProvinces = true;
        $staleRes                         = $this->getJson('/api/v1/regions/provinces', [
            'Authorization' => 'Bearer ' . $jwt,
        ]);
        $staleRes->assertStatus(200);
        $this->assertCount(2, $this->decodeJsonResponse($staleRes)['data']);
    }
}
