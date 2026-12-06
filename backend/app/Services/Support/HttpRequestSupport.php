<?php

declare(strict_types=1);

namespace App\Services\Support;

use App\Exceptions\ApiDomainException;
use stdClass;

final class HttpRequestSupport
{
    /**
     * Mem-parse raw JSON body menjadi associative array object; menolak non-object dengan 400 BAD_REQUEST.
     *
     * @return array<string, mixed>
     */
    public static function decodeJsonObjectBody(string $rawBody, bool $allowEmpty = false): array
    {
        $trimmed = trim($rawBody);
        if ($trimmed === '') {
            if ($allowEmpty) {
                return [];
            }

            throw new ApiDomainException('BAD_REQUEST', 'Payload JSON tidak boleh kosong.', 400);
        }

        $decoded = json_decode($trimmed, false);
        if (json_last_error() !== JSON_ERROR_NONE || ! ($decoded instanceof stdClass)) {
            throw new ApiDomainException('BAD_REQUEST', 'Payload JSON tidak valid atau bukan objek JSON.', 400);
        }

        /** @var array<string, mixed> $assoc */
        $assoc = json_decode($trimmed, true);

        return is_array($assoc) ? $assoc : [];
    }

    public static function parsePositiveId(string|int $rawId, string $resourceLabel = 'Sumber daya'): int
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
