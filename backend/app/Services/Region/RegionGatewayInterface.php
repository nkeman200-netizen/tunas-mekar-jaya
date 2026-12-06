<?php

declare(strict_types=1);

namespace App\Services\Region;

interface RegionGatewayInterface
{
    /**
     * @return list<array{id: int, name: string}>
     */
    public function fetchProvinces(): array;

    /**
     * @return list<array{id: int, name: string}>
     */
    public function fetchCities(int $provinceId): array;

    /**
     * @return list<array{id: int, name: string}>
     */
    public function fetchSubdistricts(int $cityId): array;
}
