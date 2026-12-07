<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\ApiDomainException;
use App\Models\UserModel;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use Config\Database;
use Config\Services;
use Throwable;

final class AdminStaffService
{
    private BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? Database::connect();
    }

    /**
     * @param array<string, mixed> $filters
     *
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listStaff(array $filters): array
    {
        $page    = max(1, min(100000, (int) ($filters['page'] ?? 1)));
        $perPage = max(1, min(50, (int) ($filters['per_page'] ?? 20)));
        $status  = strtolower(trim((string) ($filters['status'] ?? 'all')));
        $search  = trim((string) ($filters['search'] ?? ''));

        if (! in_array($status, ['all', 'active', 'inactive'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Parameter status tidak valid.',
                422,
                ['status' => 'Status harus salah satu dari: all, active, inactive.'],
            );
        }

        $builder = $this->db->table('users')
            ->select('id, name, email, phone, role, is_active, created_at, updated_at')
            ->where('role', 'staff');

        if ($status === 'active') {
            $builder->where('is_active', 1);
        } elseif ($status === 'inactive') {
            $builder->where('is_active', 0);
        }

        if ($search !== '') {
            $esc     = $this->db->likeEscapeChar;
            $escaped = str_replace([$esc, '%', '_'], [$esc . $esc, $esc . '%', $esc . '_'], $search);
            $builder->groupStart()
                ->like('name', $escaped, 'both', null, true)
                ->orLike('email', $escaped, 'both', null, true)
                ->orLike('phone', $escaped, 'both', null, true)
                ->groupEnd();
        }

        $total = $builder->countAllResults(false);
        $rows  = $builder
            ->orderBy('id', 'DESC')
            ->limit($perPage, ($page - 1) * $perPage)
            ->get()
            ->getResultArray();

        return [
            'items'    => array_map([$this, 'formatStaff'], $rows),
            'page'     => $page,
            'per_page' => $perPage,
            'total'    => $total,
        ];
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function createStaff(array $payload): array
    {
        $validated = $this->validateCreatePayload($payload);

        $existing = $this->db->table('users')
            ->select('id')
            ->where('email', $validated['email'])
            ->get()
            ->getRowArray();

        if ($existing !== null) {
            throw new ApiDomainException(
                'EMAIL_TAKEN',
                'Email tersebut sudah terdaftar pada akun lain.',
                409,
                ['email' => 'Email sudah digunakan.'],
            );
        }

        $hashAlgo     = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
        $passwordHash = password_hash($validated['password'], $hashAlgo);
        $userModel    = new UserModel($this->db);

        try {
            $id = $userModel->insert([
                'name'          => $validated['name'],
                'email'         => $validated['email'],
                'phone'         => $validated['phone'],
                'password_hash' => $passwordHash,
                'role'          => 'staff', // Paksa role=staff di server (anti privilege escalation)
                'is_active'     => 1,
                'token_version' => 1,
            ], true);
        } catch (DatabaseException $e) {
            if ($this->isDuplicateEntryError($e)) {
                throw new ApiDomainException(
                    'EMAIL_TAKEN',
                    'Email tersebut sudah terdaftar pada akun lain.',
                    409,
                    ['email' => 'Email sudah digunakan.'],
                );
            }

            throw $e;
        }

        $created = $userModel->find((int) $id);
        if (! is_array($created)) {
            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal membuat akun karyawan.', 500);
        }

        return $this->formatStaff($created);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function updateStaff(int $id, array $payload): array
    {
        if ($id <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
        }

        $validated = $this->validateUpdatePayload($payload);
        $now       = date('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();

        $staffEmail       = '';
        $shouldClearLimit = false;

        try {
            $existing = $this->db->query(
                "SELECT id, name, email, phone, role, is_active, token_version, created_at, updated_at
                 FROM users WHERE id = ? AND role = 'staff' FOR UPDATE",
                [$id],
            )->getRowArray();

            if (! is_array($existing)) {
                $this->rollbackIfActive();

                throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
            }

            $staffEmail        = (string) $existing['email'];
            $wasActive         = (int) $existing['is_active'] === 1;
            $nextActive        = $validated['is_active'];
            $passwordChanged   = $validated['password'] !== null;
            $deactivated       = $wasActive && ! $nextActive;
            $bumpTokenVersion  = $passwordChanged || $deactivated;
            $shouldClearLimit  = $passwordChanged || (! $wasActive && $nextActive);

            $setClauses = ['name = ?', 'phone = ?', 'is_active = ?', 'updated_at = ?'];
            $bindings   = [$validated['name'], $validated['phone'], $nextActive ? 1 : 0, $now];

            if ($passwordChanged) {
                $hashAlgo     = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
                $setClauses[] = 'password_hash = ?';
                $bindings[]   = password_hash((string) $validated['password'], $hashAlgo);
            }

            if ($bumpTokenVersion) {
                $setClauses[] = 'token_version = token_version + 1';
            }

            $bindings[] = $id;
            $updatedOk  = $this->db->query(
                'UPDATE users SET ' . implode(', ', $setClauses) . " WHERE id = ? AND role = 'staff'",
                $bindings,
            );

            if ($updatedOk === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui akun karyawan.', 500);
            }

            if ($passwordChanged || ! $nextActive) {
                $this->db->query(
                    'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
                    [$now, $id],
                );
            }

            if ($this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui akun karyawan.', 500);
            }

            $fresh = $this->db->query(
                "SELECT id, name, email, phone, role, is_active, created_at, updated_at FROM users WHERE id = ? AND role = 'staff'",
                [$id],
            )->getRowArray();

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui akun karyawan.', 500);
        }

        if ($shouldClearLimit && $staffEmail !== '') {
            Services::authService()->clearLoginThrottle($staffEmail);
        }
        if ($passwordChanged || ! $nextActive) {
            Services::notificationService()->revokeAllUserTokens($id);
        }

        return $this->formatStaff((array) $fresh);
    }

    /**
     * @return array<string, mixed>
     */
    public function updateStaffStatus(int $id, bool $isActive): array
    {
        if ($id <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
        }

        $now              = date('Y-m-d H:i:s');
        $staffEmail       = '';
        $shouldClearLimit = false;

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $existing = $this->db->query(
                "SELECT id, email, is_active FROM users WHERE id = ? AND role = 'staff' FOR UPDATE",
                [$id],
            )->getRowArray();

            if (! is_array($existing)) {
                $this->rollbackIfActive();

                throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
            }

            $staffEmail       = (string) $existing['email'];
            $wasActive        = (int) $existing['is_active'] === 1;
            $deactivated      = $wasActive && ! $isActive;
            $shouldClearLimit = ! $wasActive && $isActive;

            $sql = $deactivated
                ? "UPDATE users SET is_active = ?, token_version = token_version + 1, updated_at = ? WHERE id = ? AND role = 'staff'"
                : "UPDATE users SET is_active = ?, updated_at = ? WHERE id = ? AND role = 'staff'";

            $updatedOk = $this->db->query($sql, [$isActive ? 1 : 0, $now, $id]);
            if ($updatedOk === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal mengubah status akun karyawan.', 500);
            }

            if (! $isActive) {
                $this->db->query(
                    'UPDATE refresh_tokens SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL',
                    [$now, $id],
                );
            }

            if ($this->db->transStatus() === false) {
                $this->rollbackIfActive();

                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal mengubah status akun karyawan.', 500);
            }

            $fresh = $this->db->query(
                "SELECT id, name, email, phone, role, is_active, created_at, updated_at FROM users WHERE id = ? AND role = 'staff'",
                [$id],
            )->getRowArray();

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->rollbackIfActive();

            throw $e;
        } catch (Throwable $e) {
            $this->rollbackIfActive();

            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal mengubah status akun karyawan.', 500);
        }

        if ($shouldClearLimit && $staffEmail !== '') {
            Services::authService()->clearLoginThrottle($staffEmail);
        }
        if (! $isActive) {
            Services::notificationService()->revokeAllUserTokens($id);
        }

        return $this->formatStaff((array) $fresh);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{name: string, email: string, phone: ?string, password: string}
     */
    private function validateCreatePayload(array $payload): array
    {
        $errors = [];

        $name = isset($payload['name']) && is_string($payload['name']) ? trim($payload['name']) : '';
        if (mb_strlen($name) < 2 || mb_strlen($name) > 120 || preg_match('/[\x00-\x1F\x7F]/', $name) === 1) {
            $errors['name'] = 'Nama karyawan harus 2–120 karakter valid.';
        }

        $email = isset($payload['email']) && is_string($payload['email']) ? strtolower(trim($payload['email'])) : '';
        if ($email === '' || mb_strlen($email) > 191 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            $errors['email'] = 'Format alamat email tidak valid.';
        }

        $phone = $this->validateOptionalPhone($payload, $errors);

        $password = isset($payload['password']) && is_string($payload['password']) ? $payload['password'] : '';
        if (strlen($password) < 8 || strlen($password) > 72) {
            $errors['password'] = 'Kata sandi wajib 8–72 karakter.';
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
            'name'     => $name,
            'email'    => $email,
            'phone'    => $phone,
            'password' => $password,
        ];
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{name: string, phone: ?string, is_active: bool, password: ?string}
     */
    private function validateUpdatePayload(array $payload): array
    {
        $errors = [];

        $name = isset($payload['name']) && is_string($payload['name']) ? trim($payload['name']) : '';
        if (mb_strlen($name) < 2 || mb_strlen($name) > 120 || preg_match('/[\x00-\x1F\x7F]/', $name) === 1) {
            $errors['name'] = 'Nama karyawan harus 2–120 karakter valid.';
        }

        $phone = $this->validateOptionalPhone($payload, $errors);

        if (! array_key_exists('is_active', $payload) || ! is_bool($payload['is_active'])) {
            $errors['is_active'] = 'Status is_active wajib berupa boolean (true/false).';
        }

        $password = null;
        if (array_key_exists('password', $payload) && $payload['password'] !== null && $payload['password'] !== '') {
            if (! is_string($payload['password']) || strlen($payload['password']) < 8 || strlen($payload['password']) > 72) {
                $errors['password'] = 'Kata sandi baru wajib 8–72 karakter.';
            } else {
                $password = $payload['password'];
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
            'name'      => $name,
            'phone'     => $phone,
            'is_active' => (bool) $payload['is_active'],
            'password'  => $password,
        ];
    }

    /**
     * @param array<string, mixed>  $payload
     * @param array<string, string> $errors
     */
    private function validateOptionalPhone(array $payload, array &$errors): ?string
    {
        if (! array_key_exists('phone', $payload) || $payload['phone'] === null) {
            return null;
        }
        if (! is_string($payload['phone'])) {
            $errors['phone'] = 'Nomor telepon harus berupa string.';

            return null;
        }
        $trimmed = trim($payload['phone']);
        if ($trimmed === '') {
            return null;
        }
        if (mb_strlen($trimmed) < 8 || mb_strlen($trimmed) > 20 || preg_match('/^[0-9+\-\s]+$/', $trimmed) !== 1) {
            $errors['phone'] = 'Nomor telepon harus 8–20 karakter angka valid.';

            return null;
        }

        return $trimmed;
    }

    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    private function formatStaff(array $row): array
    {
        return [
            'id'         => (int) $row['id'],
            'name'       => (string) $row['name'],
            'email'      => (string) $row['email'],
            'phone'      => $row['phone'] !== null ? (string) $row['phone'] : null,
            'role'       => (string) $row['role'],
            'is_active'  => (int) $row['is_active'] === 1,
            'created_at' => (string) $row['created_at'],
            'updated_at' => (string) $row['updated_at'],
        ];
    }

    private function isDuplicateEntryError(DatabaseException $e): bool
    {
        return $e->getCode() === 1062 || str_contains($e->getMessage(), '1062') || str_contains(strtolower($e->getMessage()), 'duplicate entry');
    }

    private function rollbackIfActive(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
