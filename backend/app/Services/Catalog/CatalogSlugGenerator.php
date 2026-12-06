<?php

declare(strict_types=1);

namespace App\Services\Catalog;

final class CatalogSlugGenerator
{
    public static function slugify(string $name, string $fallback = 'item', int $maxLength = 160): string
    {
        $normalized = strtolower(trim($name));
        $ascii      = preg_replace('/[^a-z0-9]+/', '-', $normalized) ?? '';
        $trimmed    = trim($ascii, '-');

        if ($trimmed === '') {
            $trimmed = $fallback;
        }

        if (strlen($trimmed) > $maxLength) {
            $trimmed = rtrim(substr($trimmed, 0, $maxLength), '-');
        }

        return $trimmed !== '' ? $trimmed : $fallback;
    }

    /**
     * @param callable(string): bool $existsFn
     */
    public static function generateUnique(
        string $name,
        string $fallback,
        int $maxLength,
        callable $existsFn,
    ): string {
        $base = self::slugify($name, $fallback, $maxLength);
        if (! $existsFn($base)) {
            return $base;
        }

        for ($suffix = 2; $suffix <= 99; $suffix++) {
            $suffixStr = '-' . $suffix;
            $candidate = rtrim(substr($base, 0, $maxLength - strlen($suffixStr)), '-') . $suffixStr;
            if (! $existsFn($candidate)) {
                return $candidate;
            }
        }

        $randSuffix = '-' . bin2hex(random_bytes(4));

        return rtrim(substr($base, 0, $maxLength - strlen($randSuffix)), '-') . $randSuffix;
    }
}
