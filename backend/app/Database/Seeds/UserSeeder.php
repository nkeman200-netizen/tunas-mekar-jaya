<?php

declare(strict_types=1);

namespace App\Database\Seeds;

use App\Models\UserModel;
use CodeIgniter\Database\Seeder;
use RuntimeException;

final class UserSeeder extends Seeder
{
    public function run(): void
    {
        if (! in_array(ENVIRONMENT, ['development', 'testing'], true)) {
            throw new RuntimeException(
                'UserSeeder hanya boleh dijalankan pada environment development atau testing.'
            );
        }

        $password = trim((string) env('SEED_DEFAULT_PASSWORD', ''));
        if ($password === '' || strlen($password) < 12) {
            throw new RuntimeException(
                'SEED_DEFAULT_PASSWORD wajib diatur di .env lokal (minimal 12 karakter) sebelum menjalankan UserSeeder.'
            );
        }

        $hashAlgo  = defined('PASSWORD_ARGON2ID') ? PASSWORD_ARGON2ID : PASSWORD_BCRYPT;
        $userModel = new UserModel($this->db);

        $defaultUsers = [
            [
                'name'      => 'Owner Tunas Mekar Jaya',
                'email'     => 'owner@tunasmekarjaya.local',
                'phone'     => '6281200000001',
                'role'      => 'owner',
                'is_active' => 1,
            ],
            [
                'name'      => 'Staff Operasional',
                'email'     => 'staff@tunasmekarjaya.local',
                'phone'     => '6281200000002',
                'role'      => 'staff',
                'is_active' => 1,
            ],
        ];

        foreach ($defaultUsers as $user) {
            $existing = $userModel->where('email', $user['email'])->first();
            if ($existing !== null) {
                continue;
            }

            $user['password_hash'] = password_hash($password, $hashAlgo);
            $inserted              = $userModel->insert($user);
            if ($inserted === false) {
                throw new RuntimeException("Gagal menyimpan akun seeder '{$user['email']}'.");
            }
        }
    }
}
