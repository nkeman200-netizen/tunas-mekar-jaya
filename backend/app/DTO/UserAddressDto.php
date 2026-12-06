<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeInterface;
use Throwable;

/**
 * Serializer ketat alamat pengguna (konversi tipe dari MySQLi numberNative=false dan penyembunyian user_id).
 */
final class UserAddressDto
{
    /**
     * @param array<string, mixed> $row
     *
     * @return array{
     *     id: int,
     *     label: ?string,
     *     recipient_name: string,
     *     recipient_phone: string,
     *     province_id: int,
     *     province_name: string,
     *     city_id: int,
     *     city_name: string,
     *     subdistrict_id: int,
     *     subdistrict_name: string,
     *     postal_code: ?string,
     *     full_address: string,
     *     handling_notes: ?string,
     *     is_default: bool,
     *     created_at: string,
     *     updated_at: string
     * }
     */
    public static function fromRow(array $row): array
    {
        return [
            'id'               => (int) ($row['id'] ?? 0),
            'label'            => self::nullableString($row['label'] ?? null),
            'recipient_name'   => (string) ($row['recipient_name'] ?? ''),
            'recipient_phone'  => (string) ($row['recipient_phone'] ?? ''),
            'province_id'      => (int) ($row['province_id'] ?? 0),
            'province_name'    => (string) ($row['province_name'] ?? ''),
            'city_id'          => (int) ($row['city_id'] ?? 0),
            'city_name'        => (string) ($row['city_name'] ?? ''),
            'subdistrict_id'   => (int) ($row['subdistrict_id'] ?? 0),
            'subdistrict_name' => (string) ($row['subdistrict_name'] ?? ''),
            'postal_code'      => self::nullableString($row['postal_code'] ?? null),
            'full_address'     => (string) ($row['full_address'] ?? ''),
            'handling_notes'   => self::nullableString($row['handling_notes'] ?? null),
            'is_default'       => (int) ($row['is_default'] ?? 0) === 1,
            'created_at'       => self::formatIso8601((string) ($row['created_at'] ?? '')),
            'updated_at'       => self::formatIso8601((string) ($row['updated_at'] ?? '')),
        ];
    }

    /**
     * @param list<array<string, mixed>> $rows
     *
     * @return list<array{
     *     id: int,
     *     label: ?string,
     *     recipient_name: string,
     *     recipient_phone: string,
     *     province_id: int,
     *     province_name: string,
     *     city_id: int,
     *     city_name: string,
     *     subdistrict_id: int,
     *     subdistrict_name: string,
     *     postal_code: ?string,
     *     full_address: string,
     *     handling_notes: ?string,
     *     is_default: bool,
     *     created_at: string,
     *     updated_at: string
     * }>
     */
    public static function listFromRows(array $rows): array
    {
        return array_values(array_map(
            static fn (array $row): array => self::fromRow($row),
            $rows,
        ));
    }

    private static function nullableString(mixed $value): ?string
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        return $value;
    }

    private static function formatIso8601(string $rawTimestamp): string
    {
        if ($rawTimestamp === '') {
            return (new DateTimeImmutable())->format(DateTimeInterface::ATOM);
        }

        $parsed = DateTimeImmutable::createFromFormat('Y-m-d H:i:s', $rawTimestamp);
        if ($parsed !== false) {
            return $parsed->format(DateTimeInterface::ATOM);
        }

        try {
            return (new DateTimeImmutable($rawTimestamp))->format(DateTimeInterface::ATOM);
        } catch (Throwable) {
            return (new DateTimeImmutable())->format(DateTimeInterface::ATOM);
        }
    }
}
