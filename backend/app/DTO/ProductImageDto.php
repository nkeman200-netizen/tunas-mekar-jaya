<?php

declare(strict_types=1);

namespace App\DTO;

final class ProductImageDto
{
    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function fromRow(array $row): array
    {
        return [
            'id'         => (int) $row['id'],
            'product_id' => (int) $row['product_id'],
            'image_url'  => (string) $row['image_url'],
            'is_primary' => ((int) ($row['is_primary'] ?? 0)) === 1,
            'sort_order' => (int) ($row['sort_order'] ?? 0),
            'created_at' => (string) ($row['created_at'] ?? ''),
        ];
    }
}
