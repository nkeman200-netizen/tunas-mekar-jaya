<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateUserAddressesTable extends Migration
{
    public function up(): void
    {
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'user_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'label' => [
                'type'       => 'VARCHAR',
                'constraint' => 60,
                'null'       => true,
            ],
            'recipient_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
            ],
            'recipient_phone' => [
                'type'       => 'VARCHAR',
                'constraint' => 20,
            ],
            'province_id' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'province_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
            ],
            'city_id' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'city_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
            ],
            'subdistrict_id' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'subdistrict_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
            ],
            'postal_code' => [
                'type'       => 'VARCHAR',
                'constraint' => 10,
                'null'       => true,
            ],
            'full_address' => [
                'type' => 'TEXT',
            ],
            'handling_notes' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'is_default' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 0,
            ],
            'created_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'updated_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
        ]);

        $this->forge->addPrimaryKey('id');
        $this->forge->addKey(['user_id', 'is_default', 'updated_at'], false, false, 'idx_user_addresses_user_default_updated');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'CASCADE', 'CASCADE', 'fk_user_addresses_user');
        $this->forge->createTable('user_addresses', true, ['ENGINE' => 'InnoDB']);
    }

    public function down(): void
    {
        $this->forge->dropTable('user_addresses', true);
    }
}
