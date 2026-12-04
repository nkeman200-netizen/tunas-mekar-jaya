<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\DatabaseHealthException;
use Closure;
use DateTimeImmutable;
use DateTimeInterface;
use DateTimeZone;
use Throwable;

final class HealthService
{
    private const SERVICE_NAME    = 'tunas-mekar-jaya-api';
    private const CONTRACT_VERSION = '1.0.0';

    /**
     * @param (Closure(): bool)|null $dbPinger Opsional untuk dependency injection pada Unit Test
     */
    public function __construct(
        private readonly ?Closure $dbPinger = null,
    ) {
    }

    /**
     * @return array{service: string, version: string, timestamp: string}
     *
     * @throws DatabaseHealthException
     */
    public function check(): array
    {
        try {
            $ok = $this->dbPinger !== null
                ? ($this->dbPinger)()
                : $this->pingActiveDatabase();

            if (! $ok) {
                throw new DatabaseHealthException(
                    'Layanan database sementara tidak tersedia. Silakan coba lagi beberapa saat.'
                );
            }
        } catch (DatabaseHealthException $e) {
            throw $e;
        } catch (Throwable $e) {
            log_message('error', 'HealthService DB ping failed: {message}', [
                'message' => $e->getMessage(),
            ]);

            throw new DatabaseHealthException(
                'Layanan database sementara tidak tersedia. Silakan coba lagi beberapa saat.'
            );
        }

        $now = new DateTimeImmutable('now', new DateTimeZone('Asia/Jakarta'));

        return [
            'service'   => self::SERVICE_NAME,
            'version'   => self::CONTRACT_VERSION,
            'timestamp' => $now->format(DateTimeInterface::ATOM),
        ];
    }

    private function pingActiveDatabase(): bool
    {
        // Menggunakan grup koneksi aktif tanpa hardcode 'default' (aman untuk PHPUnit testing)
        $db     = db_connect();
        $result = $db->query('SELECT 1');

        return $result !== false;
    }
}
