<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeZone;

final class ReviewDto
{
    /**
     * Menyamarkan nama pembeli untuk etalase publik agar bebas kebocoran PII.
     */
    public static function maskReviewerName(?string $rawName): string
    {
        $clean = trim((string) $rawName);
        if ($clean === '') {
            return 'P***';
        }

        $parts  = preg_split('/\s+/u', $clean) ?: [];
        $masked = [];
        foreach ($parts as $part) {
            if ($part === '') {
                continue;
            }
            $len = mb_strlen($part, 'UTF-8');
            if ($len <= 1) {
                $masked[] = '*';
            } elseif ($len === 2) {
                $masked[] = mb_substr($part, 0, 1, 'UTF-8') . '*';
            } else {
                $first    = mb_substr($part, 0, 1, 'UTF-8');
                $last     = mb_substr($part, -1, 1, 'UTF-8');
                $masked[] = $first . str_repeat('*', min(4, $len - 2)) . $last;
            }
        }

        return $masked === [] ? 'P***' : implode(' ', $masked);
    }

    /**
     * @param array<string, mixed>       $row
     * @param list<array<string, mixed>> $images
     *
     * @return array<string, mixed>
     */
    public static function forPublic(array $row, array $images = []): array
    {
        return [
            'id'            => (int) $row['id'],
            'product_id'    => (int) $row['product_id'],
            'reviewer_name' => self::maskReviewerName(
                isset($row['reviewer_name']) ? (string) $row['reviewer_name'] : null,
            ),
            'rating'        => (int) $row['rating'],
            'comment'       => ($row['comment'] ?? null) !== null ? (string) $row['comment'] : null,
            'images'        => self::formatImages($images),
            'created_at'    => self::toIso8601($row['created_at'] ?? null),
        ];
    }

    /**
     * @param array<string, mixed>       $row
     * @param list<array<string, mixed>> $images
     *
     * @return array<string, mixed>
     */
    public static function forCustomerOrder(array $row, array $images = []): array
    {
        return [
            'id'            => (int) $row['id'],
            'order_id'      => (int) $row['order_id'],
            'order_item_id' => (int) $row['order_item_id'],
            'product_id'    => (int) $row['product_id'],
            'rating'        => (int) $row['rating'],
            'comment'       => ($row['comment'] ?? null) !== null ? (string) $row['comment'] : null,
            'is_hidden'     => (int) ($row['is_hidden'] ?? 0) === 1,
            'images'        => self::formatImages($images),
            'created_at'    => self::toIso8601($row['created_at'] ?? null),
        ];
    }

    /**
     * @param array<string, mixed>       $row
     * @param list<array<string, mixed>> $images
     *
     * @return array<string, mixed>
     */
    public static function forAdmin(array $row, array $images = []): array
    {
        return [
            'id'            => (int) $row['id'],
            'order_id'      => (int) $row['order_id'],
            'order_code'    => isset($row['order_code']) ? (string) $row['order_code'] : '',
            'order_item_id' => (int) $row['order_item_id'],
            'product_id'    => (int) $row['product_id'],
            'product_name'  => isset($row['product_name']) ? (string) $row['product_name'] : '',
            'product_slug'  => isset($row['product_slug']) ? (string) $row['product_slug'] : '',
            'customer'      => [
                'id'    => (int) $row['user_id'],
                'name'  => isset($row['customer_name']) ? (string) $row['customer_name'] : 'Pelanggan',
                'email' => isset($row['customer_email']) ? (string) $row['customer_email'] : '',
            ],
            'rating'        => (int) $row['rating'],
            'comment'       => ($row['comment'] ?? null) !== null ? (string) $row['comment'] : null,
            'is_hidden'     => (int) ($row['is_hidden'] ?? 0) === 1,
            'hidden_reason' => ($row['hidden_reason'] ?? null) !== null ? (string) $row['hidden_reason'] : null,
            'hidden_by'     => ($row['hidden_by'] ?? null) !== null ? (int) $row['hidden_by'] : null,
            'hidden_at'     => self::toIso8601($row['hidden_at'] ?? null),
            'images'        => self::formatImages($images),
            'created_at'    => self::toIso8601($row['created_at'] ?? null),
            'updated_at'    => self::toIso8601($row['updated_at'] ?? null),
        ];
    }

    /**
     * @param list<array<string, mixed>> $images
     *
     * @return list<array<string, mixed>>
     */
    public static function formatImages(array $images): array
    {
        return array_values(array_map(
            static fn (array $img): array => [
                'id'         => (int) $img['id'],
                'image_url'  => (string) $img['image_url'],
                'sort_order' => (int) ($img['sort_order'] ?? 0),
            ],
            $images,
        ));
    }

    private static function toIso8601(mixed $value): ?string
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        try {
            return (new DateTimeImmutable(trim($value), new DateTimeZone('UTC')))->format(DATE_ATOM);
        } catch (\Throwable) {
            return $value;
        }
    }
}
