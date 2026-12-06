<?php

declare(strict_types=1);

namespace App\DTO;

final class CategoryDto
{
    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function fromRow(array $row, ?int $productCount = null, ?int $archivedProductCount = null): array
    {
        $payload = [
            'id'          => (int) $row['id'],
            'name'        => (string) $row['name'],
            'slug'        => (string) $row['slug'],
            'description' => isset($row['description']) && $row['description'] !== '' ? (string) $row['description'] : null,
            'is_active'   => ((int) ($row['is_active'] ?? 1)) === 1,
            'created_at'  => (string) ($row['created_at'] ?? ''),
            'updated_at'  => (string) ($row['updated_at'] ?? ''),
        ];

        if ($productCount !== null) {
            $payload['product_count'] = $productCount;
        }

        if ($archivedProductCount !== null) {
            $payload['archived_product_count'] = $archivedProductCount;
        }

        return $payload;
    }

    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function summaryFromRow(array $row): array
    {
        return [
            'id'   => (int) $row['id'],
            'name' => (string) $row['name'],
            'slug' => (string) $row['slug'],
        ];
    }
}
