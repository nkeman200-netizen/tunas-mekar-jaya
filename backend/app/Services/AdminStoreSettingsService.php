<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\ApiDomainException;
use App\Models\StoreSettingModel;
use CodeIgniter\Database\BaseConnection;
use Config\Database;
use Throwable;

final class AdminStoreSettingsService
{
    private const SINGLETON_ID = 1;

    private BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? Database::connect();
    }

    /**
     * @return array<string, mixed>
     */
    public function getSettings(): array
    {
        $row = (new StoreSettingModel($this->db))->find(self::SINGLETON_ID);
        if (! is_array($row)) {
            throw new ApiDomainException(
                'NOT_FOUND',
                'Konfigurasi pengaturan toko belum ditemukan.',
                404,
            );
        }

        return $this->formatSetting($row);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function updateSettings(array $payload): array
    {
        $validated = $this->validateAndNormalize($payload);
        $now       = date('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $ok = $this->db->query(
                'INSERT INTO store_settings
                    (id, store_name, origin_province_id, origin_city_id, origin_subdistrict_id, origin_label, protective_packaging_fee, whatsapp_number, store_address, created_at, updated_at)
                 VALUES
                    (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                 ON DUPLICATE KEY UPDATE
                    store_name = VALUES(store_name),
                    origin_province_id = VALUES(origin_province_id),
                    origin_city_id = VALUES(origin_city_id),
                    origin_subdistrict_id = VALUES(origin_subdistrict_id),
                    origin_label = VALUES(origin_label),
                    protective_packaging_fee = VALUES(protective_packaging_fee),
                    whatsapp_number = VALUES(whatsapp_number),
                    store_address = VALUES(store_address),
                    updated_at = VALUES(updated_at)',
                [
                    self::SINGLETON_ID,
                    $validated['store_name'],
                    $validated['origin_province_id'],
                    $validated['origin_city_id'],
                    $validated['origin_subdistrict_id'],
                    $validated['origin_label'],
                    $validated['protective_packaging_fee'],
                    $validated['whatsapp_number'],
                    $validated['store_address'],
                    $now,
                    $now,
                ],
            );

            if ($ok === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'INTERNAL_SERVER_ERROR',
                    'Gagal menyimpan pengaturan toko.',
                    500,
                );
            }

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw new ApiDomainException(
                'INTERNAL_SERVER_ERROR',
                'Gagal menyimpan pengaturan toko.',
                500,
            );
        }

        return $this->getSettings();
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    private function validateAndNormalize(array $payload): array
    {
        $errors = [];

        $storeName = isset($payload['store_name']) && is_string($payload['store_name'])
            ? trim($payload['store_name'])
            : '';
        $nameLen = mb_strlen($storeName);
        if ($nameLen < 2 || $nameLen > 120) {
            $errors['store_name'] = 'Nama toko harus 2–120 karakter.';
        }

        $storeAddress = isset($payload['store_address']) && is_string($payload['store_address'])
            ? trim($payload['store_address'])
            : '';
        $addrLen = mb_strlen($storeAddress);
        if ($addrLen < 5 || $addrLen > 1000) {
            $errors['store_address'] = 'Alamat toko harus 5–1000 karakter.';
        }

        $fee = $this->parseStrictInt($payload['protective_packaging_fee'] ?? null);
        if ($fee === null || $fee < 0 || $fee > 10000000) {
            $errors['protective_packaging_fee'] = 'Biaya kemasan protektif harus bilangan bulat 0 hingga 10.000.000.';
        }

        $waRaw = isset($payload['whatsapp_number']) && is_string($payload['whatsapp_number'])
            ? trim($payload['whatsapp_number'])
            : '';
        $waNormalized = $this->normalizeWhatsapp($waRaw);
        if ($waNormalized === null) {
            $errors['whatsapp_number'] = 'Nomor WhatsApp harus valid (format 08... atau 628..., 10–15 digit).';
        }

        // Aturan all-or-nothing untuk origin_province_id, origin_city_id, origin_subdistrict_id + origin_label
        $provVal = $payload['origin_province_id'] ?? null;
        $cityVal = $payload['origin_city_id'] ?? null;
        $subVal  = $payload['origin_subdistrict_id'] ?? null;
        $lblVal  = $payload['origin_label'] ?? null;

        $anyOriginProvided = $provVal !== null || $cityVal !== null || $subVal !== null;
        $originProvinceId  = null;
        $originCityId      = null;
        $originSubId       = null;
        $originLabel       = null;

        if ($anyOriginProvided) {
            $originProvinceId = $this->parseStrictInt($provVal);
            $originCityId     = $this->parseStrictInt($cityVal);
            $originSubId      = $this->parseStrictInt($subVal);

            if ($originProvinceId === null || $originProvinceId < 1 || $originProvinceId > 4294967295) {
                $errors['origin_province_id'] = 'ID Provinsi asal wajib berupa bilangan bulat positif yang valid.';
            }
            if ($originCityId === null || $originCityId < 1 || $originCityId > 4294967295) {
                $errors['origin_city_id'] = 'ID Kota/Kabupaten asal wajib berupa bilangan bulat positif yang valid.';
            }
            if ($originSubId === null || $originSubId < 1 || $originSubId > 4294967295) {
                $errors['origin_subdistrict_id'] = 'ID Kecamatan asal wajib berupa bilangan bulat positif yang valid.';
            }

            $trimmedLabel = is_string($lblVal) ? trim($lblVal) : '';
            if ($trimmedLabel === '' || mb_strlen($trimmedLabel) > 255) {
                $errors['origin_label'] = 'Label lokasi asal wajib diisi (maks. 255 karakter) saat ID wilayah asal ditetapkan.';
            } else {
                $originLabel = $trimmedLabel;
            }
        } elseif ($lblVal !== null) {
            if (! is_string($lblVal) || mb_strlen(trim($lblVal)) > 255) {
                $errors['origin_label'] = 'Label lokasi asal maksimal 255 karakter.';
            } else {
                $trimmed     = trim($lblVal);
                $originLabel = $trimmed === '' ? null : $trimmed;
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

        return [
            'store_name'               => $storeName,
            'origin_province_id'       => $originProvinceId,
            'origin_city_id'           => $originCityId,
            'origin_subdistrict_id'    => $originSubId,
            'origin_label'             => $originLabel,
            'protective_packaging_fee' => $fee,
            'whatsapp_number'          => $waNormalized,
            'store_address'            => $storeAddress,
        ];
    }

    private function parseStrictInt(mixed $value): ?int
    {
        if (is_int($value)) {
            return $value;
        }
        if (is_string($value) && preg_match('/^-?\d+$/', trim($value)) === 1) {
            return (int) trim($value);
        }

        return null;
    }

    private function normalizeWhatsapp(string $raw): ?string
    {
        $digits = preg_replace('/[\s\-\+\(\)]/', '', $raw) ?? '';
        if ($digits === '' || preg_match('/^\d+$/', $digits) !== 1) {
            return null;
        }
        if (str_starts_with($digits, '0')) {
            $digits = '62' . substr($digits, 1);
        }
        if (preg_match('/^62\d{8,13}$/', $digits) !== 1) {
            return null;
        }

        return $digits;
    }

    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    private function formatSetting(array $row): array
    {
        return [
            'id'                       => (int) $row['id'],
            'store_name'               => (string) $row['store_name'],
            'origin_province_id'       => $row['origin_province_id'] !== null ? (int) $row['origin_province_id'] : null,
            'origin_city_id'           => $row['origin_city_id'] !== null ? (int) $row['origin_city_id'] : null,
            'origin_subdistrict_id'    => $row['origin_subdistrict_id'] !== null ? (int) $row['origin_subdistrict_id'] : null,
            'origin_label'             => $row['origin_label'] !== null ? (string) $row['origin_label'] : null,
            'protective_packaging_fee' => (int) $row['protective_packaging_fee'],
            'whatsapp_number'          => (string) $row['whatsapp_number'],
            'store_address'            => (string) $row['store_address'],
            'updated_at'               => (string) $row['updated_at'],
        ];
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
