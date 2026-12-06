<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Database\Seeds\StoreSettingSeeder;
use App\Exceptions\ApiDomainException;
use App\Models\StoreSettingModel;
use App\Services\StoreHelpService;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;

final class StoreHelpServiceTest extends CIUnitTestCase
{
    use DatabaseTestTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    public function testGetPublicHelpNormalizesWhatsappNumberAndBuildsWaMeUrl(): void
    {
        $this->seed(StoreSettingSeeder::class);
        (new StoreSettingModel())->update(1, [
            'whatsapp_number' => '0812-3456-7890',
        ]);

        $service = new StoreHelpService(db_connect());
        $data    = $service->getPublicHelp();

        $this->assertSame('Tunas Mekar Jaya', $data['store_name']);
        $this->assertSame('6281234567890', $data['whatsapp_number']);
        $this->assertSame('https://wa.me/6281234567890', $data['whatsapp_url']);
        $this->assertSame('Cilacap, Jawa Tengah', $data['store_address']);
        $this->assertArrayNotHasKey('protective_packaging_fee', $data);
    }

    public function testGetPublicHelpNormalizesLeadingEightWithoutZero(): void
    {
        $this->seed(StoreSettingSeeder::class);
        (new StoreSettingModel())->update(1, [
            'whatsapp_number' => '81299990000',
        ]);

        $data = (new StoreHelpService(db_connect()))->getPublicHelp();

        $this->assertSame('6281299990000', $data['whatsapp_number']);
        $this->assertSame('https://wa.me/6281299990000', $data['whatsapp_url']);
    }

    public function testGetPublicHelpThrows503WhenUnseededOrInvalidWhatsappNumber(): void
    {
        $service = new StoreHelpService(db_connect());

        // 1. Belum di-seed -> 503
        try {
            $service->getPublicHelp();
            $this->fail('Wajib melempar 503 bila store_settings id=1 belum ada.');
        } catch (ApiDomainException $e) {
            $this->assertSame(503, $e->getStatusCode());
            $this->assertSame('SERVICE_UNAVAILABLE', $e->getErrorCode());
        }

        // 2. Nomor WA rusak (< 8 digit) -> 503
        $this->seed(StoreSettingSeeder::class);
        (new StoreSettingModel())->update(1, [
            'whatsapp_number' => '0812',
        ]);

        try {
            $service->getPublicHelp();
            $this->fail('Nomor WA rusak (<8 digit) wajib melempar 503.');
        } catch (ApiDomainException $e) {
            $this->assertSame(503, $e->getStatusCode());
            $this->assertSame('SERVICE_UNAVAILABLE', $e->getErrorCode());
        }
    }
}
