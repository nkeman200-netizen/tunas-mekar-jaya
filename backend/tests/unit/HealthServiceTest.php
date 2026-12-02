<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\DatabaseHealthException;
use App\Services\HealthService;
use CodeIgniter\Test\CIUnitTestCase;
use DateTimeInterface;
use RuntimeException;

final class HealthServiceTest extends CIUnitTestCase
{
    public function testCheckReturnsValidMetadataWhenDatabasePingSucceeds(): void
    {
        $service = new HealthService(static fn (): bool => true);
        $result  = $service->check();

        $this->assertSame('tunas-mekar-jaya-api', $result['service']);
        $this->assertSame('1.0.0', $result['version']);
        $this->assertIsString($result['timestamp']);
        $this->assertNotFalse(
            \DateTimeImmutable::createFromFormat(DateTimeInterface::ATOM, $result['timestamp']),
            'Timestamp harus mengikuti format ISO-8601 (ATOM).',
        );
    }

    public function testCheckThrowsSafeDatabaseHealthExceptionWhenDatabasePingFails(): void
    {
        $service = new HealthService(static function (): bool {
            throw new RuntimeException('mysqli_sql_exception: Access denied for user root@127.0.0.1');
        });

        try {
            $service->check();
            $this->fail('HealthService::check() wajib melempar DatabaseHealthException saat DB gagal.');
        } catch (DatabaseHealthException $e) {
            $this->assertStringNotContainsString('root', $e->getMessage());
            $this->assertStringNotContainsString('127.0.0.1', $e->getMessage());
            $this->assertStringNotContainsString('mysqli', strtolower($e->getMessage()));
        }
    }
}
