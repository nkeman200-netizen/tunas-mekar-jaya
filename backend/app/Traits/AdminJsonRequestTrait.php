<?php

declare(strict_types=1);

namespace App\Traits;

use App\Exceptions\ApiDomainException;
use CodeIgniter\HTTP\IncomingRequest;
use stdClass;

trait AdminJsonRequestTrait
{
    /**
     * Mem-parse body JSON sebagai object associative array; menolak non-object dengan 400 BAD_REQUEST.
     *
     * @return array<string, mixed>
     */
    protected function parseJsonObjectBody(): array
    {
        /** @var IncomingRequest $request */
        $request = $this->request;
        $rawBody = trim((string) $request->getBody());

        if ($rawBody === '') {
            throw new ApiDomainException('BAD_REQUEST', 'Payload JSON tidak boleh kosong.', 400);
        }

        $decoded = json_decode($rawBody, false);
        if (json_last_error() !== JSON_ERROR_NONE || ! ($decoded instanceof stdClass)) {
            throw new ApiDomainException('BAD_REQUEST', 'Payload JSON tidak valid atau bukan objek JSON.', 400);
        }

        /** @var array<string, mixed> $assoc */
        $assoc = json_decode($rawBody, true);

        return is_array($assoc) ? $assoc : [];
    }

    /**
     * @param array<string, mixed>  $data
     * @param array<string, string> $errors
     */
    protected function extractRequiredString(
        array $data,
        string $field,
        string $label,
        int $minLen,
        int $maxLen,
        array &$errors,
    ): string {
        if (! array_key_exists($field, $data) || ! is_string($data[$field])) {
            $errors[$field] = "{$label} wajib berupa teks.";

            return '';
        }

        $val = trim($data[$field]);
        $len = mb_strlen($val);
        if ($len < $minLen || $len > $maxLen) {
            $errors[$field] = "{$label} harus terdiri dari {$minLen} hingga {$maxLen} karakter.";
        }

        return $val;
    }

    /**
     * @param array<string, mixed>  $data
     * @param array<string, string> $errors
     */
    protected function extractOptionalNullableString(
        array $data,
        string $field,
        string $label,
        int $maxLen,
        array &$errors,
    ): ?string {
        if (! array_key_exists($field, $data) || $data[$field] === null) {
            return null;
        }

        if (! is_string($data[$field])) {
            $errors[$field] = "{$label} harus berupa teks atau null.";

            return null;
        }

        $val = trim($data[$field]);
        if ($val === '') {
            return null;
        }

        if (mb_strlen($val) > $maxLen) {
            $errors[$field] = "{$label} maksimal {$maxLen} karakter.";
        }

        return $val;
    }

    /**
     * @param array<string, mixed>  $data
     * @param array<string, string> $errors
     */
    protected function extractRequiredInt(
        array $data,
        string $field,
        string $label,
        int $min,
        int $max,
        array &$errors,
    ): int {
        if (! array_key_exists($field, $data) || ! is_int($data[$field])) {
            $errors[$field] = "{$label} wajib berupa bilangan bulat.";

            return $min;
        }

        $val = $data[$field];
        if ($val < $min || $val > $max) {
            $errors[$field] = "{$label} harus bernilai antara {$min} hingga {$max}.";
        }

        return $val;
    }

    /**
     * @param array<string, mixed>  $data
     * @param array<string, string> $errors
     */
    protected function extractOptionalBool(
        array $data,
        string $field,
        string $label,
        bool $default,
        array &$errors,
    ): bool {
        if (! array_key_exists($field, $data)) {
            return $default;
        }

        if (! is_bool($data[$field])) {
            $errors[$field] = "{$label} harus berupa boolean (true/false).";

            return $default;
        }

        return $data[$field];
    }

    protected function parsePositivePathId(string|int $rawId, string $resourceLabel = 'Sumber daya'): int
    {
        if (is_int($rawId)) {
            $id = $rawId;
        } elseif (strlen($rawId) <= 18 && preg_match('/^[1-9]\d*$/', $rawId) === 1) {
            $id = (int) $rawId;
        } else {
            throw new ApiDomainException('NOT_FOUND', "{$resourceLabel} tidak ditemukan.", 404);
        }

        if ($id <= 0) {
            throw new ApiDomainException('NOT_FOUND', "{$resourceLabel} tidak ditemukan.", 404);
        }

        return $id;
    }
}
