<?php

declare(strict_types=1);

namespace App\Traits;

use App\Exceptions\ApiDomainException;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use Config\Services;
use stdClass;

trait JsonRequestValidationTrait
{
    /**
     * @param array<string, list<string>> $rules
     * @param array{
     *     trimStrings?: list<string>,
     *     rawStrings?: list<string>,
     *     nullableStrings?: list<string>,
     *     ints?: list<string>,
     *     bools?: list<string>
     * } $typeSpec
     *
     * @return array<string, mixed>
     */
    protected function validatedJsonPayload(array $rules, array $typeSpec = []): array
    {
        $payload = $this->extractJsonObjectPayload();
        $errors  = [];

        foreach ($typeSpec['trimStrings'] ?? [] as $field) {
            if (! array_key_exists($field, $payload)) {
                continue;
            }

            if (! is_string($payload[$field])) {
                $errors[$field] = "Field {$field} wajib berupa teks.";
                continue;
            }

            $payload[$field] = trim($payload[$field]);
        }

        foreach ($typeSpec['rawStrings'] ?? [] as $field) {
            if (! array_key_exists($field, $payload)) {
                continue;
            }

            if (! is_string($payload[$field])) {
                $errors[$field] = "Field {$field} wajib berupa teks.";
            }
        }

        foreach ($typeSpec['nullableStrings'] ?? [] as $field) {
            if (! array_key_exists($field, $payload)) {
                continue;
            }

            $val = $payload[$field];
            if ($val === null) {
                continue;
            }

            if (! is_string($val)) {
                $errors[$field] = "Field {$field} wajib berupa teks atau null.";
                continue;
            }

            $trimmed         = trim($val);
            $payload[$field] = $trimmed === '' ? null : $trimmed;
        }

        foreach ($typeSpec['ints'] ?? [] as $field) {
            if (! array_key_exists($field, $payload)) {
                continue;
            }

            if (! is_int($payload[$field])) {
                $errors[$field] = "Field {$field} wajib berupa bilangan bulat.";
            }
        }

        foreach ($typeSpec['bools'] ?? [] as $field) {
            if (! array_key_exists($field, $payload)) {
                continue;
            }

            if (! is_bool($payload[$field])) {
                $errors[$field] = "Field {$field} wajib berupa boolean.";
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                $errors,
            );
        }

        $validation = Services::validation(null, false);
        $validation->setRules($rules);

        if (! $validation->run($payload)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                $validation->getErrors(),
            );
        }

        $allowedKeys = array_flip(array_merge(
            array_keys($rules),
            $typeSpec['trimStrings'] ?? [],
            $typeSpec['rawStrings'] ?? [],
            $typeSpec['nullableStrings'] ?? [],
            $typeSpec['ints'] ?? [],
            $typeSpec['bools'] ?? [],
        ));

        return array_intersect_key($payload, $allowedKeys);
    }

    /**
     * @return array<string, mixed>
     */
    protected function extractJsonObjectPayload(): array
    {
        try {
            $raw = $this->request->getJSON(false);
        } catch (HTTPException) {
            throw new ApiDomainException('BAD_REQUEST', 'Body JSON tidak valid.', 400);
        }

        if (! ($raw instanceof stdClass)) {
            throw new ApiDomainException('BAD_REQUEST', 'Body permintaan wajib berupa objek JSON.', 400);
        }

        /** @var array<string, mixed> $decoded */
        $decoded = $this->request->getJSON(true);

        return is_array($decoded) ? $decoded : [];
    }
}
