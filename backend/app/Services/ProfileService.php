<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use RuntimeException;

final class ProfileService
{
    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(?BaseConnection $db = null)
    {
        /** @var BaseConnection<object, object> $conn */
        $conn     = $db ?? db_connect();
        $this->db = $conn;
    }

    /**
     * @return array{
     *     id: int,
     *     name: string,
     *     email: string,
     *     phone: ?string,
     *     role: string,
     *     is_active: bool,
     *     created_at: string
     * }
     */
    public function getProfile(AuthenticatedUser $user): array
    {
        $row = $this->db->table('users')
            ->select('id, name, email, phone, role, is_active, token_version, created_at')
            ->where('id', $user->id)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException('UNAUTHORIZED', 'Akun pengguna tidak ditemukan.', 401);
        }

        return AuthenticatedUser::fromRow($row)->toPublicArray();
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{
     *     id: int,
     *     name: string,
     *     email: string,
     *     phone: ?string,
     *     role: string,
     *     is_active: bool,
     *     created_at: string
     * }
     */
    public function updateProfile(AuthenticatedUser $user, array $payload): array
    {
        $updateData = [
            'name'       => (string) $payload['name'],
            'updated_at' => date('Y-m-d H:i:s', time()),
        ];

        // Hanya ubah phone jika key dikirim eksplisit di JSON; jika absen pertahankan nomor lama
        if (array_key_exists('phone', $payload)) {
            $rawPhone            = $payload['phone'];
            $updateData['phone'] = (is_string($rawPhone) && trim($rawPhone) !== '') ? trim($rawPhone) : null;
        }

        $updated = $this->db->table('users')
            ->where('id', $user->id)
            ->update($updateData);

        if ($updated === false) {
            throw new RuntimeException('Gagal memperbarui profil pengguna.');
        }

        return $this->getProfile($user);
    }
}
