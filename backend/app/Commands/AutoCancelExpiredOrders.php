<?php

declare(strict_types=1);

namespace App\Commands;

use CodeIgniter\CLI\BaseCommand;
use CodeIgniter\CLI\CLI;
use Config\Services;
use Throwable;

final class AutoCancelExpiredOrders extends BaseCommand
{
    protected $group       = 'Orders';
    protected $name        = 'orders:auto-cancel';
    protected $description = 'Membatalkan pesanan Belum Bayar yang melewati batas 1 jam dan mengembalikan stok secara atomik.';
    protected $usage       = 'orders:auto-cancel [--limit 100 | --limit=100]';
    protected $options     = [
        '--limit' => 'Jumlah maksimum pesanan kedaluwarsa yang diproses dalam satu kali eksekusi (1-500, default: 100).',
    ];

    /**
     * @param array<int|string, mixed> $params
     */
    public function run(array $params)
    {
        $limit = $this->resolveLimit($params);
        if ($limit === null) {
            CLI::error('Opsi --limit harus berupa bilangan bulat antara 1 sampai 500.');

            return EXIT_ERROR;
        }

        try {
            $summary = Services::orderAutoCancelService()->cancelExpiredOrders($limit);
        } catch (Throwable $e) {
            CLI::error('Gagal menjalankan auto-cancel pesanan: ' . $e->getMessage());

            return EXIT_ERROR;
        }

        CLI::write(
            sprintf(
                'Auto-cancel selesai: scanned=%d, cancelled=%d, skipped=%d, failed=%d',
                $summary['scanned'],
                $summary['cancelled'],
                $summary['skipped'],
                $summary['failed'],
            ),
            'green',
        );

        if ($summary['failed'] > 0) {
            foreach ($summary['errors'] as $err) {
                CLI::error($err);
            }

            return EXIT_ERROR;
        }

        return EXIT_SUCCESS;
    }

    /**
     * Mendukung kedua bentuk opsi CLI CI4: `--limit 50` dan `--limit=50`.
     *
     * @param array<int|string, mixed> $params
     */
    private function resolveLimit(array $params): ?int
    {
        $rawLimit = null;
        $hasFlag  = false;

        if (array_key_exists('limit', $params)) {
            $hasFlag  = true;
            $rawLimit = $params['limit'];
        } else {
            foreach ($params as $key => $val) {
                if (is_string($key) && str_starts_with($key, 'limit=')) {
                    $hasFlag  = true;
                    $rawLimit = substr($key, strlen('limit='));
                    break;
                }
                if (is_string($val) && str_starts_with($val, '--limit=')) {
                    $hasFlag  = true;
                    $rawLimit = substr($val, strlen('--limit='));
                    break;
                }
            }
        }

        if (! $hasFlag) {
            $cliOpt = CLI::getOption('limit');
            if ($cliOpt !== null) {
                $hasFlag  = true;
                $rawLimit = $cliOpt;
            } else {
                foreach (CLI::getOptions() as $key => $val) {
                    if (is_string($key) && str_starts_with($key, 'limit=')) {
                        $hasFlag  = true;
                        $rawLimit = substr($key, strlen('limit='));
                        break;
                    }
                }
            }
        }

        if (! $hasFlag) {
            return 100;
        }

        if (! is_string($rawLimit) || ! ctype_digit($rawLimit)) {
            return null;
        }

        $limit = (int) $rawLimit;

        return ($limit >= 1 && $limit <= 500) ? $limit : null;
    }
}
