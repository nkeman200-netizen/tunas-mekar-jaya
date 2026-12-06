<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\UserAddressDto;
use App\Exceptions\ApiDomainException;
use App\Models\UserAddressModel;
use App\Services\Region\RegionService;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use RuntimeException;
use Throwable;

final class AddressService
{
    public const MAX_ADDRESSES_PER_USER = 10;

    private RegionService $regionService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?RegionService $regionService = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                = $db ?? db_connect();
        $this->regionService = $regionService ?? Services::regionService();
        $this->db            = $conn;
    }

    /**
     * @return list<array<string, mixed>>
     */
    public function listForUser(int $userId): array
    {
        /** @var list<array<string, mixed>> $rows */
        $rows = $this->db->table('user_addresses')
            ->where('user_id', $userId)
            ->orderBy('is_default', 'DESC')
            ->orderBy('updated_at', 'DESC')
            ->orderBy('id', 'DESC')
            ->get()
            ->getResultArray();

        return UserAddressDto::listFromRows($rows);
    }

    /**
     * @return array<string, mixed>
     */
    public function findForUser(int $userId, int $addressId): array
    {
        $row = $this->findOwnedRow($userId, $addressId);
        if ($row === null) {
            throw new ApiDomainException('NOT_FOUND', 'Alamat tidak ditemukan.', 404);
        }

        return UserAddressDto::fromRow($row);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function create(int $userId, array $payload): array
    {
        // Early check di luar transaksi sebelum memanggil gateway eksternal (C1)
        if ($this->countUserAddresses($userId) >= self::MAX_ADDRESSES_PER_USER) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Maksimal 10 alamat tersimpan per akun.',
                422,
                ['addresses' => 'Maksimal 10 alamat tersimpan per akun.'],
            );
        }

        $provinceId    = (int) $payload['province_id'];
        $cityId        = (int) $payload['city_id'];
        $subdistrictId = (int) $payload['subdistrict_id'];
        $regionNames   = $this->regionService->verifyHierarchy($provinceId, $cityId, $subdistrictId);

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $this->lockUserRow($userId);

            $count = $this->countUserAddresses($userId);
            if ($count >= self::MAX_ADDRESSES_PER_USER) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Maksimal 10 alamat tersimpan per akun.',
                    422,
                    ['addresses' => 'Maksimal 10 alamat tersimpan per akun.'],
                );
            }

            $makeDefault = ($count === 0) || (($payload['is_default'] ?? false) === true);
            $nowSql      = date('Y-m-d H:i:s', time());

            if ($makeDefault) {
                $this->clearDefaultForUser($userId, $nowSql);
            }

            $sanitizedData = $this->buildSanitizedAddressData(
                $userId,
                $payload,
                $regionNames,
                $makeDefault ? 1 : 0,
            );

            $model    = new UserAddressModel($this->db);
            $newIdRaw = $model->insert($sanitizedData, true);
            $newId    = is_int($newIdRaw) || is_numeric($newIdRaw) ? (int) $newIdRaw : 0;

            if ($newId <= 0 || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal menyimpan alamat baru.');
            }

            $freshRow = $this->findOwnedRow($userId, $newId);
            if ($freshRow === null) {
                $this->rollbackIfActive();

                throw new RuntimeException('Alamat baru tidak ditemukan setelah disimpan.');
            }

            $this->db->transCommit();

            return UserAddressDto::fromRow($freshRow);
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function update(int $userId, int $addressId, array $payload): array
    {
        // Early check di luar transaksi & I/O eksternal (C1)
        $preCheckRow = $this->findOwnedRow($userId, $addressId);
        if ($preCheckRow === null) {
            throw new ApiDomainException('NOT_FOUND', 'Alamat tidak ditemukan.', 404);
        }

        if (
            (int) ($preCheckRow['is_default'] ?? 0) === 1
            && array_key_exists('is_default', $payload)
            && $payload['is_default'] === false
        ) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Alamat utama tidak dapat dinonaktifkan langsung; jadikan alamat lain sebagai utama terlebih dahulu.',
                422,
                ['is_default' => 'Alamat utama tidak dapat dinonaktifkan langsung; jadikan alamat lain sebagai utama terlebih dahulu.'],
            );
        }

        $provinceId    = (int) $payload['province_id'];
        $cityId        = (int) $payload['city_id'];
        $subdistrictId = (int) $payload['subdistrict_id'];
        $regionNames   = $this->regionService->verifyHierarchy($provinceId, $cityId, $subdistrictId);

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $this->lockUserRow($userId);

            $existing = $this->findOwnedRow($userId, $addressId);
            if ($existing === null) {
                $this->rollbackIfActive();

                throw new ApiDomainException('NOT_FOUND', 'Alamat tidak ditemukan.', 404);
            }

            $currentlyDefault = (int) ($existing['is_default'] ?? 0) === 1;
            if ($currentlyDefault && array_key_exists('is_default', $payload) && $payload['is_default'] === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Alamat utama tidak dapat dinonaktifkan langsung; jadikan alamat lain sebagai utama terlebih dahulu.',
                    422,
                    ['is_default' => 'Alamat utama tidak dapat dinonaktifkan langsung; jadikan alamat lain sebagai utama terlebih dahulu.'],
                );
            }

            $newDefault = array_key_exists('is_default', $payload)
                ? ($payload['is_default'] === true ? 1 : 0)
                : ($currentlyDefault ? 1 : 0);

            $nowSql = date('Y-m-d H:i:s', time());
            if ($newDefault === 1) {
                $this->clearDefaultForUser($userId, $nowSql);
            }

            $sanitizedData = $this->buildSanitizedAddressData(
                $userId,
                $payload,
                $regionNames,
                $newDefault,
            );
            unset($sanitizedData['user_id']);
            $sanitizedData['updated_at'] = $nowSql;

            $updated = $this->db->table('user_addresses')
                ->where('id', $addressId)
                ->where('user_id', $userId)
                ->update($sanitizedData);

            if ($updated === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal memperbarui alamat.');
            }

            $freshRow = $this->findOwnedRow($userId, $addressId);
            if ($freshRow === null) {
                $this->rollbackIfActive();

                throw new RuntimeException('Alamat tidak ditemukan setelah diperbarui.');
            }

            $this->db->transCommit();

            return UserAddressDto::fromRow($freshRow);
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    /**
     * @return array<string, mixed>
     */
    public function setDefault(int $userId, int $addressId): array
    {
        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $this->lockUserRow($userId);

            $existing = $this->findOwnedRow($userId, $addressId);
            if ($existing === null) {
                $this->rollbackIfActive();

                throw new ApiDomainException('NOT_FOUND', 'Alamat tidak ditemukan.', 404);
            }

            $nowSql = date('Y-m-d H:i:s', time());
            $this->clearDefaultForUser($userId, $nowSql);

            $updated = $this->db->table('user_addresses')
                ->where('id', $addressId)
                ->where('user_id', $userId)
                ->update([
                    'is_default' => 1,
                    'updated_at' => $nowSql,
                ]);

            if ($updated === false || $this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal menetapkan alamat utama.');
            }

            $freshRow = $this->findOwnedRow($userId, $addressId);
            if ($freshRow === null) {
                $this->rollbackIfActive();

                throw new RuntimeException('Alamat tidak ditemukan setelah penetapan utama.');
            }

            $this->db->transCommit();

            return UserAddressDto::fromRow($freshRow);
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    public function delete(int $userId, int $addressId): void
    {
        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $this->lockUserRow($userId);

            $existing = $this->findOwnedRow($userId, $addressId);
            if ($existing === null) {
                $this->rollbackIfActive();

                throw new ApiDomainException('NOT_FOUND', 'Alamat tidak ditemukan.', 404);
            }

            $wasDefault = (int) ($existing['is_default'] ?? 0) === 1;

            $deleted = $this->db->table('user_addresses')
                ->where('id', $addressId)
                ->where('user_id', $userId)
                ->delete();

            if ($deleted === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Gagal menghapus alamat.');
            }

            if ($wasDefault) {
                $replacement = $this->db->table('user_addresses')
                    ->where('user_id', $userId)
                    ->orderBy('updated_at', 'DESC')
                    ->orderBy('id', 'DESC')
                    ->limit(1)
                    ->get()
                    ->getRowArray();

                if (is_array($replacement)) {
                    $promoted = $this->db->table('user_addresses')
                        ->where('id', (int) $replacement['id'])
                        ->where('user_id', $userId)
                        ->update([
                            'is_default' => 1,
                            'updated_at' => date('Y-m-d H:i:s', time()),
                        ]);

                    if ($promoted === false) {
                        $this->rollbackIfActive();

                        throw new RuntimeException('Gagal mempromosikan alamat pengganti sebagai utama.');
                    }
                }
            }

            if ($this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new RuntimeException('Transaksi penghapusan alamat gagal.');
            }

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw $e;
        }
    }

    private function lockUserRow(int $userId): void
    {
        $row = $this->db->query(
            'SELECT id FROM users WHERE id = ? FOR UPDATE',
            [$userId],
        )->getRowArray();

        if (! is_array($row)) {
            $this->rollbackIfActive();

            throw new ApiDomainException('UNAUTHORIZED', 'Akun pengguna tidak ditemukan.', 401);
        }
    }

    private function countUserAddresses(int $userId): int
    {
        return (int) $this->db->table('user_addresses')
            ->where('user_id', $userId)
            ->countAllResults();
    }

    /**
     * @return array<string, mixed>|null
     */
    private function findOwnedRow(int $userId, int $addressId): ?array
    {
        $row = $this->db->table('user_addresses')
            ->where('id', $addressId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        return is_array($row) ? $row : null;
    }

    private function clearDefaultForUser(int $userId, string $nowSql): void
    {
        $cleared = $this->db->table('user_addresses')
            ->where('user_id', $userId)
            ->where('is_default', 1)
            ->update([
                'is_default' => 0,
                'updated_at' => $nowSql,
            ]);

        if ($cleared === false) {
            throw new RuntimeException('Gagal mereset status alamat utama.');
        }
    }

    /**
     * @param array<string, mixed>                                                       $payload
     * @param array{province_name: string, city_name: string, subdistrict_name: string} $regionNames
     *
     * @return array<string, mixed>
     */
    private function buildSanitizedAddressData(
        int $userId,
        array $payload,
        array $regionNames,
        int $isDefaultInt,
    ): array {
        return [
            'user_id'          => $userId,
            'label'            => $this->nullableTrimmed($payload['label'] ?? null),
            'recipient_name'   => trim((string) $payload['recipient_name']),
            'recipient_phone'  => trim((string) $payload['recipient_phone']),
            'province_id'      => (int) $payload['province_id'],
            'province_name'    => $regionNames['province_name'],
            'city_id'          => (int) $payload['city_id'],
            'city_name'        => $regionNames['city_name'],
            'subdistrict_id'   => (int) $payload['subdistrict_id'],
            'subdistrict_name' => $regionNames['subdistrict_name'],
            'postal_code'      => $this->nullableTrimmed($payload['postal_code'] ?? null),
            'full_address'     => trim((string) $payload['full_address']),
            'handling_notes'   => $this->nullableTrimmed($payload['handling_notes'] ?? null),
            'is_default'       => $isDefaultInt,
        ];
    }

    private function nullableTrimmed(mixed $value): ?string
    {
        if (! is_string($value)) {
            return null;
        }

        $trimmed = trim($value);

        return $trimmed === '' ? null : $trimmed;
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
