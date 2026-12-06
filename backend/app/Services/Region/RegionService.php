<?php

declare(strict_types=1);

namespace App\Services\Region;

use App\DTO\RegionItemDto;
use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use RuntimeException;
use Throwable;

final class RegionService
{
    public const CACHE_TTL_SECONDS = 2592000; // 30 hari

    private RegionGatewayInterface $gateway;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private string $lockDir;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?RegionGatewayInterface $gateway = null,
        ?BaseConnection $db = null,
        ?string $lockDir = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn          = $db ?? db_connect();
        $this->gateway = $gateway ?? Services::regionGateway();
        $this->db      = $conn;
        $this->lockDir = rtrim($lockDir ?? (WRITEPATH . 'cache'), '/\\');
    }

    /**
     * @return list<array{id: int, name: string}>
     */
    public function getProvinces(): array
    {
        return $this->getCachedOrFetch(
            'province',
            null,
            fn (): array => $this->gateway->fetchProvinces(),
        );
    }

    /**
     * @return list<array{id: int, name: string}>
     */
    public function getCities(int $provinceId): array
    {
        // Anti-Cache Penetration: pastikan provinceId eksis di daftar provinsi resmi sebelum hit gateway
        $provinces = $this->getProvinces();
        $valid     = false;
        foreach ($provinces as $province) {
            if ($province['id'] === $provinceId) {
                $valid = true;
                break;
            }
        }

        if (! $valid) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['province_id' => 'Provinsi tidak ditemukan dalam daftar wilayah resmi.'],
            );
        }

        return $this->getCachedOrFetch(
            'city',
            $provinceId,
            fn (): array => $this->gateway->fetchCities($provinceId),
        );
    }

    /**
     * @return list<array{id: int, name: string}>
     */
    public function getSubdistricts(int $cityId, ?int $provinceId = null): array
    {
        $cityRow = $this->findRegionById('city', $cityId);

        // Cold-cache & expired-parent self-healing (W4 Opsi B): muat/refresh cache kota induk bila province_id tersedia
        if ($provinceId !== null && ($cityRow === null || ! $this->isCacheFresh([$cityRow]))) {
            $this->getCities($provinceId);
            $cityRow = $this->findRegionById('city', $cityId);
        }

        if ($cityRow === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['city_id' => 'Kota/Kabupaten tidak ditemukan atau belum dimuat dari provinsi induk.'],
            );
        }

        if ($provinceId !== null && (int) ($cityRow['parent_id'] ?? 0) !== $provinceId) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['city_id' => 'Kota/Kabupaten tidak termasuk dalam provinsi yang dipilih.'],
            );
        }

        return $this->getCachedOrFetch(
            'subdistrict',
            $cityId,
            fn (): array => $this->gateway->fetchSubdistricts($cityId),
        );
    }

    /**
     * @return array{province_name: string, city_name: string, subdistrict_name: string}
     */
    public function verifyHierarchy(int $provinceId, int $cityId, int $subdistrictId): array
    {
        $provinces    = $this->getProvinces();
        $provinceName = $this->findNameById($provinces, $provinceId);
        if ($provinceName === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['province_id' => 'Provinsi yang dipilih tidak valid.'],
            );
        }

        $cities   = $this->getCities($provinceId);
        $cityName = $this->findNameById($cities, $cityId);
        if ($cityName === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['city_id' => 'Kota/Kabupaten tidak cocok dengan provinsi yang dipilih.'],
            );
        }

        $subdistricts    = $this->getSubdistricts($cityId, $provinceId);
        $subdistrictName = $this->findNameById($subdistricts, $subdistrictId);
        if ($subdistrictName === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['subdistrict_id' => 'Kecamatan tidak cocok dengan kota/kabupaten yang dipilih.'],
            );
        }

        return [
            'province_name'    => $provinceName,
            'city_name'        => $cityName,
            'subdistrict_name' => $subdistrictName,
        ];
    }

    /**
     * @param callable(): list<array{id: int, name: string}> $fetcher
     *
     * @return list<array{id: int, name: string}>
     */
    private function getCachedOrFetch(string $type, ?int $parentId, callable $fetcher): array
    {
        $cachedRows = $this->readCacheRows($type, $parentId);
        if ($this->isCacheFresh($cachedRows)) {
            return RegionItemDto::listFromCacheRows($cachedRows);
        }

        if (! is_dir($this->lockDir) && ! mkdir($this->lockDir, 0775, true) && ! is_dir($this->lockDir)) {
            throw new RuntimeException('Gagal menyiapkan direktori lock cache wilayah.');
        }

        $lockPath = $this->lockDir . DIRECTORY_SEPARATOR . 'region_' . $type . '_' . ($parentId ?? 0) . '.lock';
        $lockFp   = fopen($lockPath, 'c+');
        if ($lockFp === false) {
            throw new RuntimeException('Gagal membuka file lock cache wilayah.');
        }

        try {
            flock($lockFp, LOCK_EX);

            // Double-checked locking setelah memperoleh flock
            $cachedRows = $this->readCacheRows($type, $parentId);
            if ($this->isCacheFresh($cachedRows)) {
                return RegionItemDto::listFromCacheRows($cachedRows);
            }

            try {
                $freshItems = $fetcher();
            } catch (RegionGatewayException $e) {
                if ($cachedRows !== []) {
                    log_message('warning', 'RegionService menggunakan stale cache ({type}:{parent}): {reason}', [
                        'type'   => $type,
                        'parent' => $parentId ?? 0,
                        'reason' => $e->getMessage(),
                    ]);

                    return RegionItemDto::listFromCacheRows($cachedRows);
                }

                throw new ApiDomainException(
                    'SERVICE_UNAVAILABLE',
                    'Layanan data wilayah sementara tidak tersedia.',
                    503,
                );
            }

            if ($freshItems === []) {
                if ($cachedRows !== []) {
                    log_message('warning', 'RegionService memakai cache stale karena respons gateway kosong ({type}:{parent}).', [
                        'type'   => $type,
                        'parent' => $parentId ?? 0,
                    ]);

                    return RegionItemDto::listFromCacheRows($cachedRows);
                }

                return [];
            }

            $this->replaceCacheRows($type, $parentId, $freshItems);

            return $this->sortAndDeduplicateItems($freshItems);
        } finally {
            flock($lockFp, LOCK_UN);
            fclose($lockFp);
        }
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function readCacheRows(string $type, ?int $parentId): array
    {
        $builder = $this->db->table('region_cache')
            ->select('region_id, parent_id, name, cached_at')
            ->where('region_type', $type);

        if ($parentId === null) {
            $builder->where('parent_id', null);
        } else {
            $builder->where('parent_id', $parentId);
        }

        /** @var list<array<string, mixed>> $rows */
        $rows = $builder
            ->orderBy('name', 'ASC')
            ->orderBy('region_id', 'ASC')
            ->get()
            ->getResultArray();

        return $rows;
    }

    /**
     * @return array<string, mixed>|null
     */
    private function findRegionById(string $type, int $regionId): ?array
    {
        $row = $this->db->table('region_cache')
            ->select('region_id, parent_id, name, cached_at')
            ->where('region_type', $type)
            ->where('region_id', $regionId)
            ->get()
            ->getRowArray();

        return is_array($row) ? $row : null;
    }

    /**
     * @param list<array<string, mixed>> $rows
     */
    private function isCacheFresh(array $rows): bool
    {
        if ($rows === []) {
            return false;
        }

        $cutoff = time() - self::CACHE_TTL_SECONDS;
        foreach ($rows as $row) {
            $cachedTs = strtotime((string) ($row['cached_at'] ?? ''));
            if ($cachedTs === false || $cachedTs <= $cutoff) {
                return false;
            }
        }

        return true;
    }

    /**
     * @param list<array{id: int, name: string}> $items
     */
    private function replaceCacheRows(string $type, ?int $parentId, array $items): void
    {
        $nowSql = date('Y-m-d H:i:s', time());
        $ids    = array_values(array_unique(array_map(
            static fn (array $item): int => $item['id'],
            $items,
        )));

        $batchRows = [];
        $seenIds   = [];
        foreach ($items as $item) {
            if (isset($seenIds[$item['id']])) {
                continue;
            }
            $seenIds[$item['id']] = true;

            $batchRows[] = [
                'region_type' => $type,
                'region_id'   => $item['id'],
                'parent_id'   => $parentId,
                'name'        => $item['name'],
                'cached_at'   => $nowSql,
                'created_at'  => $nowSql,
                'updated_at'  => $nowSql,
            ];
        }

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $scopeDelete = $this->db->table('region_cache')->where('region_type', $type);
            if ($parentId === null) {
                $scopeDelete->where('parent_id', null);
            } else {
                $scopeDelete->where('parent_id', $parentId);
            }
            $scopeDelete->delete();

            if ($ids !== []) {
                $this->db->table('region_cache')
                    ->where('region_type', $type)
                    ->whereIn('region_id', $ids)
                    ->delete();
            }

            if ($batchRows !== []) {
                $this->db->table('region_cache')->insertBatch($batchRows);
            }

            if ($this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal memperbarui cache wilayah ke database.');
            }

            $this->db->transCommit();
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    /**
     * @param list<array{id: int, name: string}> $items
     *
     * @return list<array{id: int, name: string}>
     */
    private function sortAndDeduplicateItems(array $items): array
    {
        $byId = [];
        foreach ($items as $item) {
            if (! isset($byId[$item['id']])) {
                $byId[$item['id']] = $item;
            }
        }

        $result = array_values($byId);
        usort($result, static function (array $a, array $b): int {
            $nameCmp = strcasecmp($a['name'], $b['name']);

            return $nameCmp !== 0 ? $nameCmp : ($a['id'] <=> $b['id']);
        });

        return $result;
    }

    /**
     * @param list<array{id: int, name: string}> $items
     */
    private function findNameById(array $items, int $id): ?string
    {
        foreach ($items as $item) {
            if ($item['id'] === $id) {
                return $item['name'];
            }
        }

        return null;
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
