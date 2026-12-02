<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateStoreSettingsTable extends Migration
{
    public function up(): void
    {
        $this->forge->addField([
            'id' => [
                'type'     => 'TINYINT',
                'unsigned' => true,
            ],
            'store_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
            ],
            'origin_province_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'origin_city_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'origin_subdistrict_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'origin_label' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'protective_packaging_fee' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'whatsapp_number' => [
                'type'       => 'VARCHAR',
                'constraint' => 20,
            ],
            'store_address' => [
                'type' => 'TEXT',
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

        if (! $this->db->tableExists('store_settings')) {
            $this->forge->addPrimaryKey('id');
            $this->forge->createTable('store_settings', true, ['ENGINE' => 'InnoDB']);

            // Kunci single-row invariant di level engine MySQL/MariaDB
            $this->db->query(
                'ALTER TABLE `store_settings` ADD CONSTRAINT `chk_store_settings_single_row` CHECK (`id` = 1)'
            );
        }
    }

    public function down(): void
    {
        $this->forge->dropTable('store_settings', true);
    }
}
