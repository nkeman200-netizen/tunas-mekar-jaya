<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeZone;

final class VoucherDto
{
    /**
     * Format lengkap voucher untuk panel manajemen Owner.
     *
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function forOwner(array $row, ?DateTimeImmutable $nowUtc = null): array
    {
        $now       = $nowUtc ?? new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $startsAt  = self::toIso8601($row['starts_at'] ?? null);
        $expiresAt = self::toIso8601($row['expires_at'] ?? null);
        $isActive  = (int) ($row['is_active'] ?? 0) === 1;
        $quota     = (int) ($row['quota'] ?? 0);
        $usedCount = (int) ($row['used_count'] ?? 0);

        $isExpired = false;
        if (isset($row['expires_at']) && is_string($row['expires_at']) && trim($row['expires_at']) !== '') {
            try {
                $expDt     = new DateTimeImmutable(trim($row['expires_at']), new DateTimeZone('UTC'));
                $isExpired = $expDt <= $now;
            } catch (\Throwable) {
                $isExpired = false;
            }
        }

        return [
            'id'                  => (int) $row['id'],
            'code'                => (string) $row['code'],
            'name'                => (string) $row['name'],
            'description'         => ($row['description'] ?? null) !== null ? (string) $row['description'] : null,
            'discount_type'       => (string) $row['discount_type'],
            'discount_value'      => (int) $row['discount_value'],
            'max_discount_amount' => ($row['max_discount_amount'] ?? null) !== null ? (int) $row['max_discount_amount'] : null,
            'min_purchase'        => (int) ($row['min_purchase'] ?? 0),
            'quota'               => $quota,
            'used_count'          => $usedCount,
            'remaining_quota'     => max(0, $quota - $usedCount),
            'starts_at'           => $startsAt,
            'expires_at'          => $expiresAt,
            'is_active'           => $isActive,
            'is_expired'          => $isExpired,
            'created_by'          => ($row['created_by'] ?? null) !== null ? (int) $row['created_by'] : null,
            'created_at'          => self::toIso8601($row['created_at'] ?? null),
            'updated_at'          => self::toIso8601($row['updated_at'] ?? null),
        ];
    }

    /**
     * Format terbatas untuk validasi voucher pada sisi Customer (tanpa kebocoran kuota/field internal Owner).
     *
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    public static function forCustomerValidation(array $row): array
    {
        return [
            'code'                => (string) $row['code'],
            'name'                => (string) $row['name'],
            'description'         => ($row['description'] ?? null) !== null ? (string) $row['description'] : null,
            'discount_type'       => (string) $row['discount_type'],
            'discount_value'      => (int) $row['discount_value'],
            'max_discount_amount' => ($row['max_discount_amount'] ?? null) !== null ? (int) $row['max_discount_amount'] : null,
            'min_purchase'        => (int) ($row['min_purchase'] ?? 0),
            'expires_at'          => self::toIso8601($row['expires_at'] ?? null),
        ];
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
