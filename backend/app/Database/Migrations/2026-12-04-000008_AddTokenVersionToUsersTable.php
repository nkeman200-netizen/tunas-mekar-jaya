<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class AddTokenVersionToUsersTable extends Migration
{
    public function up(): void
    {
        $this->db->resetDataCache();

        if (! $this->db->fieldExists('token_version', 'users')) {
            $this->forge->addColumn('users', [
                'token_version' => [
                    'type'     => 'INT',
                    'unsigned' => true,
                    'null'     => false,
                    'default'  => 1,
                    'after'    => 'is_active',
                ],
            ]);
            $this->db->resetDataCache();
        }
    }

    public function down(): void
    {
        $this->db->resetDataCache();

        if ($this->db->fieldExists('token_version', 'users')) {
            $this->forge->dropColumn('users', 'token_version');
            $this->db->resetDataCache();
        }
    }
}
