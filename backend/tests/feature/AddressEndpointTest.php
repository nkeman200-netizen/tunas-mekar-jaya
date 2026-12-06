<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use CodeIgniter\Test\TestResponse;
use Config\Services;
use DateTimeImmutable;
use DateTimeInterface;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeRegionGateway;

final class AddressEndpointTest extends CIUnitTestCase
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
        Services::resetSingle('addressService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('regionGateway');
        Services::resetSingle('regionService');
        Services::resetSingle('addressService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testAddressEndpointsRejectGuestWith401AndStaffOrOwnerWith403(): void
    {
        $this->getJson('/api/v1/addresses')->assertStatus(401);
        $this->postJson('/api/v1/addresses', [])->assertStatus(401);

        foreach (['staff', 'owner'] as $role) {
            $user = $this->createUserFixture(['role' => $role]);
            $jwt  = $this->issueJwtForUserRow($user);
            $hdr  = ['Authorization' => 'Bearer ' . $jwt];

            $this->getJson('/api/v1/addresses', $hdr)->assertStatus(403);
            $this->postJson('/api/v1/addresses', $this->validPayload(), $hdr)->assertStatus(403);
            $this->getJson('/api/v1/addresses/1', $hdr)->assertStatus(403);
            $this->putJson('/api/v1/addresses/1', $this->validPayload(), $hdr)->assertStatus(403);
            $this->deleteJson('/api/v1/addresses/1', $hdr)->assertStatus(403);
            $this->patchJson('/api/v1/addresses/1/default', [], $hdr)->assertStatus(403);
        }
    }

    public function testCreateListShowAndServerVerifiedRegionSnapshotWithStrictDtoTypes(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $jwt      = $this->issueJwtForUserRow($customer);
        $hdr      = ['Authorization' => 'Bearer ' . $jwt];

        // Client mencoba spoofing user_id dan nama wilayah palsu
        $payload = array_merge($this->validPayload(), [
            'user_id'          => 99999,
            'province_name'    => 'PROVINSI PALSU',
            'city_name'        => 'KOTA PALSU',
            'subdistrict_name' => 'KECAMATAN PALSU',
            'is_default'       => false, // alamat pertama tetap dipaksa default=true
        ]);

        $createRes = $this->postJson('/api/v1/addresses', $payload, $hdr);
        $createRes->assertStatus(201);
        $this->assertStringContainsString('no-store', strtolower($createRes->response()->getHeaderLine('Cache-Control')));

        $created = $this->decodeJsonResponse($createRes)['data'];
        $this->assertIsInt($created['id']);
        $this->assertIsInt($created['province_id']);
        $this->assertIsInt($created['city_id']);
        $this->assertIsInt($created['subdistrict_id']);
        $this->assertIsBool($created['is_default']);
        $this->assertTrue($created['is_default']);
        $this->assertArrayNotHasKey('user_id', $created);

        // Nama wilayah wajib berasal dari server/region_cache
        $this->assertSame('JAWA TENGAH', $created['province_name']);
        $this->assertSame('KAB. CILACAP', $created['city_name']);
        $this->assertSame('CILACAP SELATAN', $created['subdistrict_name']);
        $this->assertNotFalse(DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, (string) $created['created_at']));
        $this->assertNotFalse(DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, (string) $created['updated_at']));

        $listRes = $this->getJson('/api/v1/addresses', $hdr);
        $listRes->assertStatus(200);
        $listJson = $this->decodeJsonResponse($listRes);
        $this->assertCount(1, $listJson['data']);
        $this->assertSame($created['id'], $listJson['data'][0]['id']);

        $showRes = $this->getJson('/api/v1/addresses/' . $created['id'], $hdr);
        $showRes->assertStatus(200);
        $this->assertSame($created['id'], $this->decodeJsonResponse($showRes)['data']['id']);
    }

    public function testIdorCrossUserAccessReturnsUniform404NotFound(): void
    {
        $ownerA = $this->createUserFixture(['role' => 'customer']);
        $userB  = $this->createUserFixture(['role' => 'customer']);
        $hdrA   = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($ownerA)];
        $hdrB   = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($userB)];

        $created = $this->decodeJsonResponse(
            $this->postJson('/api/v1/addresses', $this->validPayload(), $hdrA)
        )['data'];
        $idA = (int) $created['id'];

        foreach ([
            $this->getJson('/api/v1/addresses/' . $idA, $hdrB),
            $this->putJson('/api/v1/addresses/' . $idA, $this->validPayload(), $hdrB),
            $this->deleteJson('/api/v1/addresses/' . $idA, $hdrB),
            $this->patchJson('/api/v1/addresses/' . $idA . '/default', [], $hdrB),
        ] as $idorRes) {
            $idorRes->assertStatus(404);
            $this->assertSame('NOT_FOUND', $this->decodeJsonResponse($idorRes)['code']);
        }
    }

    public function testMaxTenAddressesHardLimitAndAtomicSinglePrimaryRotation(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $ids = [];
        for ($i = 1; $i <= 10; $i++) {
            $res = $this->postJson('/api/v1/addresses', array_merge($this->validPayload(), [
                'label'          => 'Alamat ' . $i,
                'recipient_name' => 'Penerima ' . $i,
                'is_default'     => false,
            ]), $hdr);
            $res->assertStatus(201);
            $ids[] = (int) $this->decodeJsonResponse($res)['data']['id'];
        }

        // Alamat ke-11 wajib ditolak 422
        $eleventh = $this->postJson('/api/v1/addresses', $this->validPayload(), $hdr);
        $eleventh->assertStatus(422);
        $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($eleventh)['code']);

        // Pindahkan default ke alamat ke-5 via PATCH
        $patchRes = $this->patchJson('/api/v1/addresses/' . $ids[4] . '/default', [], $hdr);
        $patchRes->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($patchRes)['data']['is_default']);

        // Verifikasi tepat 1 alamat utama di DB dan urutan list menempatkan utama di paling atas
        $list = $this->decodeJsonResponse($this->getJson('/api/v1/addresses', $hdr))['data'];
        $this->assertSame($ids[4], $list[0]['id']);
        $defaultCount = count(array_filter($list, static fn (array $item): bool => $item['is_default'] === true));
        $this->assertSame(1, $defaultCount);

        // PUT pada alamat utama tanpa mengirim key is_default tetap mempertahankan true (W3)
        $keepDefaultPut = $this->putJson('/api/v1/addresses/' . $ids[4], array_merge($this->validPayload(), [
            'label'          => '',
            'postal_code'    => '',
            'handling_notes' => '',
        ]), $hdr);
        $keepDefaultPut->assertStatus(200);
        $keepData = $this->decodeJsonResponse($keepDefaultPut)['data'];
        $this->assertTrue($keepData['is_default']);
        $this->assertNull($keepData['label']);
        $this->assertNull($keepData['postal_code']);
        $this->assertNull($keepData['handling_notes']);

        // PUT pada alamat utama dengan is_default: false eksplisit wajib ditolak 422
        $turnOffDefault = $this->putJson('/api/v1/addresses/' . $ids[4], array_merge($this->validPayload(), [
            'is_default' => false,
        ]), $hdr);
        $turnOffDefault->assertStatus(422);
        $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($turnOffDefault)['code']);

        // Hapus alamat utama ($ids[4]) -> otomatis mempromosikan 1 alamat tersisa terbaru menjadi default
        $deleteDefault = $this->deleteJson('/api/v1/addresses/' . $ids[4], $hdr);
        $deleteDefault->assertStatus(200);
        $this->assertNull($this->decodeJsonResponse($deleteDefault)['data']);

        $afterDelete = $this->decodeJsonResponse($this->getJson('/api/v1/addresses', $hdr))['data'];
        $this->assertCount(9, $afterDelete);
        $this->assertTrue($afterDelete[0]['is_default']);
        $newDefaultCount = count(array_filter($afterDelete, static fn (array $item): bool => $item['is_default'] === true));
        $this->assertSame(1, $newDefaultCount);

        // PUT pada alamat non-utama dengan is_default: true memindahkan status utama ke alamat target
        $nonDefaultId = (int) $afterDelete[1]['id'];
        $promoteViaPut = $this->putJson('/api/v1/addresses/' . $nonDefaultId, array_merge($this->validPayload(), [
            'label'      => 'Dipindah Utama',
            'is_default' => true,
        ]), $hdr);
        $promoteViaPut->assertStatus(200);
        $this->assertTrue($this->decodeJsonResponse($promoteViaPut)['data']['is_default']);

        $afterPromote = $this->decodeJsonResponse($this->getJson('/api/v1/addresses', $hdr))['data'];
        $this->assertSame($nonDefaultId, $afterPromote[0]['id']);
        $this->assertSame(1, count(array_filter($afterPromote, static fn (array $item): bool => $item['is_default'] === true)));

        // Hapus seluruh alamat hingga alamat utama terakhir dihapus (1 -> 0 alamat)
        foreach ($afterPromote as $item) {
            $del = $this->deleteJson('/api/v1/addresses/' . $item['id'], $hdr);
            $del->assertStatus(200);
        }
        $emptyList = $this->decodeJsonResponse($this->getJson('/api/v1/addresses', $hdr))['data'];
        $this->assertSame([], $emptyList);
    }

    public function testAddressValidationRejectsTypeJugglingInvalidPhoneAndMismatchedHierarchy(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $cases = [
            // Boolean string "false" palsu & null palsu
            array_merge($this->validPayload(), ['is_default' => 'false']),
            array_merge($this->validPayload(), ['is_default' => null]),
            // Integer sebagai string "10" ditolak
            array_merge($this->validPayload(), ['province_id' => '10']),
            // Nomor telepon tanpa digit (W1)
            array_merge($this->validPayload(), ['recipient_phone' => '--------']),
            // Kode pos bukan 5 digit
            array_merge($this->validPayload(), ['postal_code' => '1234']),
            // Kombinasi hierarki wilayah tidak cocok (city 101 milik prov 10, tapi subdistrict 1010 milik city 102)
            array_merge($this->validPayload(), ['subdistrict_id' => 1010]),
        ];

        foreach ($cases as $badPayload) {
            $res = $this->postJson('/api/v1/addresses', $badPayload, $hdr);
            $res->assertStatus(422);
            $this->assertSame('VALIDATION_ERROR', $this->decodeJsonResponse($res)['code']);
        }
    }

    /**
     * @return array<string, mixed>
     */
    private function validPayload(): array
    {
        return [
            'label'           => 'Rumah',
            'recipient_name'  => 'Sari Melati',
            'recipient_phone' => '081234567890',
            'province_id'     => 10,
            'city_id'         => 101,
            'subdistrict_id'  => 1001,
            'postal_code'     => '53211',
            'full_address'    => 'Jl. Anggrek No. 12, RT 02 RW 04',
            'handling_notes'  => 'Taruh di teras teduh',
            'is_default'      => true,
        ];
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $headers
     */
    private function patchJson(string $path, array $payload, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody(json_encode($payload, JSON_THROW_ON_ERROR))
            ->call('PATCH', $path);
    }

    /**
     * @param array<string, string> $headers
     */
    private function deleteJson(string $path, array $headers = []): TestResponse
    {
        $mergedHeaders = array_merge([
            'Accept' => 'application/json',
        ], $headers);

        return $this->withHeaders($mergedHeaders)
            ->withBody('')
            ->call('DELETE', $path);
    }
}
