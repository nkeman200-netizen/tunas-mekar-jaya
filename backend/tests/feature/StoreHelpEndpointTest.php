<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Database\Seeds\StoreSettingSeeder;
use App\Models\StoreSettingModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Tests\Support\AuthTestFixtureTrait;

final class StoreHelpEndpointTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
    }

    protected function tearDown(): void
    {
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testGuestCanFetchPublicStoreHelpWithoutSensitiveFields(): void
    {
        $this->seed(StoreSettingSeeder::class);

        $result = $this->getJson('/api/v1/store/help');

        $result->assertStatus(200);
        $json = $this->decodeJsonResponse($result);

        $this->assertSame('success', $json['status']);
        $this->assertSame('/api/v1/store/help', $json['links']['self']);
        $this->assertSame('Tunas Mekar Jaya', $json['data']['store_name']);
        $this->assertSame('6281200000000', $json['data']['whatsapp_number']);
        $this->assertSame('https://wa.me/6281200000000', $json['data']['whatsapp_url']);
        $this->assertSame('Cilacap, Jawa Tengah', $json['data']['store_address']);
        $this->assertArrayNotHasKey('protective_packaging_fee', $json['data']);
        $this->assertArrayNotHasKey('origin_city_id', $json['data']);
    }

    public function testStoreHelpReturns503WhenSettingsMissingOrInvalid(): void
    {
        $unseeded = $this->getJson('/api/v1/store/help');
        $unseeded->assertStatus(503);
        $this->assertSame('SERVICE_UNAVAILABLE', $this->decodeJsonResponse($unseeded)['code']);

        $this->seed(StoreSettingSeeder::class);
        (new StoreSettingModel())->update(1, ['whatsapp_number' => 'abc']);

        $broken = $this->getJson('/api/v1/store/help');
        $broken->assertStatus(503);
        $this->assertSame('SERVICE_UNAVAILABLE', $this->decodeJsonResponse($broken)['code']);
    }
}
