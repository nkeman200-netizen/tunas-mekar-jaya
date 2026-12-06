<?php

declare(strict_types=1);

namespace Tests\Support;

use App\Services\Region\RegionGatewayException;
use App\Services\Region\RegionGatewayInterface;

/**
 * Deterministic in-memory stub for RajaOngkir Komerce V2 gateway in PHPUnit.
 */
final class FakeRegionGateway implements RegionGatewayInterface
{
    public int $provinceCalls = 0;

    /** @var array<int, int> */
    public array $cityCalls = [];

    /** @var array<int, int> */
    public array $subdistrictCalls = [];

    public bool $failProvinces    = false;
    public bool $failCities       = false;
    public bool $failSubdistricts = false;

    /** @var list<array{id: int, name: string}> */
    public array $provinces = [
        ['id' => 10, 'name' => 'JAWA TENGAH'],
        ['id' => 11, 'name' => 'JAWA TIMUR'],
    ];

    /** @var array<int, list<array{id: int, name: string}>> */
    public array $citiesByProvince = [
        10 => [
            ['id' => 101, 'name' => 'KAB. CILACAP'],
            ['id' => 102, 'name' => 'KAB. BANYUMAS'],
        ],
        11 => [
            ['id' => 201, 'name' => 'KOTA SURABAYA'],
        ],
    ];

    /** @var array<int, list<array{id: int, name: string}>> */
    public array $subdistrictsByCity = [
        101 => [
            ['id' => 1001, 'name' => 'CILACAP SELATAN'],
            ['id' => 1002, 'name' => 'MAOS'],
        ],
        102 => [
            ['id' => 1010, 'name' => 'PURWOKERTO TIMUR'],
        ],
        201 => [
            ['id' => 2001, 'name' => 'GUBENG'],
        ],
    ];

    public function fetchProvinces(): array
    {
        $this->provinceCalls++;

        if ($this->failProvinces) {
            throw new RegionGatewayException('Simulasi RajaOngkir provinces gagal.');
        }

        return $this->provinces;
    }

    public function fetchCities(int $provinceId): array
    {
        $this->cityCalls[$provinceId] = ($this->cityCalls[$provinceId] ?? 0) + 1;

        if ($this->failCities) {
            throw new RegionGatewayException('Simulasi RajaOngkir cities gagal.');
        }

        return $this->citiesByProvince[$provinceId] ?? [];
    }

    public function fetchSubdistricts(int $cityId): array
    {
        $this->subdistrictCalls[$cityId] = ($this->subdistrictCalls[$cityId] ?? 0) + 1;

        if ($this->failSubdistricts) {
            throw new RegionGatewayException('Simulasi RajaOngkir subdistricts gagal.');
        }

        return $this->subdistrictsByCity[$cityId] ?? [];
    }
}
