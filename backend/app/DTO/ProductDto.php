<?php

declare(strict_types=1);

namespace App\DTO;

final class ProductDto
{
    /**
     * @param array<string, mixed>       $row
     * @param array<string, mixed>|null  $category
     * @param list<array<string, mixed>> $images
     *
     * @return array<string, mixed>
     */
    public static function fromRow(array $row, ?array $category, array $images): array
    {
        $deletedAt = isset($row['deleted_at']) && $row['deleted_at'] !== '' ? (string) $row['deleted_at'] : null;

        return [
            'id'                      => (int) $row['id'],
            'category_id'             => (int) $row['category_id'],
            'category'                => $category,
            'name'                    => (string) $row['name'],
            'slug'                    => (string) $row['slug'],
            'description'             => (string) $row['description'],
            'price'                   => (int) $row['price'],
            'stock'                   => (int) $row['stock'],
            'weight_grams'            => (int) $row['weight_grams'],
            'pot_size'                => isset($row['pot_size']) && $row['pot_size'] !== '' ? (string) $row['pot_size'] : null,
            'leaf_condition'          => isset($row['leaf_condition']) && $row['leaf_condition'] !== '' ? (string) $row['leaf_condition'] : null,
            'growing_medium'          => isset($row['growing_medium']) && $row['growing_medium'] !== '' ? (string) $row['growing_medium'] : null,
            'care_tips'               => isset($row['care_tips']) && $row['care_tips'] !== '' ? (string) $row['care_tips'] : null,
            'butuh_kemasan_protektif' => ((int) ($row['butuh_kemasan_protektif'] ?? 0)) === 1,
            'is_active'               => ((int) ($row['is_active'] ?? 1)) === 1,
            'is_archived'             => $deletedAt !== null,
            'images'                  => $images,
            'created_at'              => (string) ($row['created_at'] ?? ''),
            'updated_at'              => (string) ($row['updated_at'] ?? ''),
            'deleted_at'              => $deletedAt,
        ];
    }
}
