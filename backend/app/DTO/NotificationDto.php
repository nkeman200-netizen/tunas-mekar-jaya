<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeZone;

final class NotificationDto
{
    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function fromRow(array $row): array
    {
        $decodedData = null;
        if (is_string($row['data_json'] ?? null) && trim($row['data_json']) !== '') {
            $parsed = json_decode($row['data_json'], true);
            if (is_array($parsed) && $parsed !== []) {
                $decodedData = $parsed;
            }
        }

        return [
            'id'         => (int) $row['id'],
            'order_id'   => ($row['order_id'] ?? null) !== null ? (int) $row['order_id'] : null,
            'type'       => (string) $row['type'],
            'title'      => (string) $row['title'],
            'body'       => (string) $row['body'],
            'data'       => $decodedData,
            'is_read'    => (bool) ((int) ($row['is_read'] ?? 0)),
            'read_at'    => self::toIso8601($row['read_at'] ?? null),
            'created_at' => self::toIso8601($row['created_at'] ?? null),
        ];
    }

    private static function toIso8601(mixed $value): ?string
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        $dt = DateTimeImmutable::createFromFormat('Y-m-d H:i:s', trim($value), new DateTimeZone('UTC'));
        if ($dt === false) {
            return null;
        }

        return $dt->format(DateTimeImmutable::ATOM);
    }
}
