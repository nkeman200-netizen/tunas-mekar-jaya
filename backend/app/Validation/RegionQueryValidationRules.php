<?php

declare(strict_types=1);

namespace App\Validation;

use App\Exceptions\ApiDomainException;

final class RegionQueryValidationRules
{
    public static function parseRequiredPositiveInt(mixed $raw, string $fieldName): int
    {
        if (is_array($raw) || is_bool($raw) || $raw === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                [$fieldName => "Parameter {$fieldName} wajib berupa bilangan bulat positif."],
            );
        }

        $str = trim((string) $raw);
        if (preg_match('/^[1-9]\d{0,9}$/', $str) !== 1 || (int) $str > 4294967295) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                [$fieldName => "Parameter {$fieldName} wajib berupa bilangan bulat positif (1–4294967295)."],
            );
        }

        return (int) $str;
    }

    public static function parseOptionalPositiveInt(mixed $raw, string $fieldName): ?int
    {
        if ($raw === null || $raw === '') {
            return null;
        }

        return self::parseRequiredPositiveInt($raw, $fieldName);
    }
}
