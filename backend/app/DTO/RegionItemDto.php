<?php

declare(strict_types=1);

namespace App\DTO;

/**
 * Serializer ketat wilayah (menjamin `id` adalah `region_id` integer, bukan PK internal `region_cache.id`).
 */
final class RegionItemDto
{
    /**
     * @param array<string, mixed> $row
     *
     * @return array{id: int, name: string}
     */
    public static function fromCacheRow(array $row): array
    {
        return [
            'id'   => (int) ($row['region_id'] ?? $row['id'] ?? 0),
            'name' => (string) ($row['name'] ?? ''),
        ];
    }

    /**
     * @param list<array<string, mixed>> $rows
     *
     * @return list<array{id: int, name: string}>
     */
    public static function listFromCacheRows(array $rows): array
    {
        return array_values(array_map(
            static fn (array $row): array => self::fromCacheRow($row),
            $rows,
        ));
    }
}
