<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateVouchersTable extends Migration
{
    public function up(): void
    {
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'code' => [
                'type'       => 'VARCHAR',
                'constraint' => 40,
            ],
            'name' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
            ],
            'description' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'discount_type' => [
                'type'       => 'VARCHAR',
                'constraint' => 16,
            ],
            'discount_value' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'max_discount_amount' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
            ],
            'min_purchase' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'quota' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'used_count' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'starts_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'expires_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'is_active' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 1,
            ],
            'created_by' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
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
        $this->forge->addUniqueKey('code', 'uq_vouchers_code');
        $this->forge->addKey(['is_active', 'starts_at', 'expires_at'], false, false, 'idx_vouchers_active_period');
        $this->forge->addForeignKey('created_by', 'users', 'id', 'SET NULL', 'CASCADE', 'fk_vouchers_created_by');
        $this->forge->createTable('vouchers', true, ['ENGINE' => 'InnoDB', 'DEFAULT CHARSET' => 'utf8mb4', 'COLLATE' => 'utf8mb4_unicode_ci']);

        $this->forge->addColumn('orders', [
            'voucher_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
                'after'    => 'voucher_code',
            ],
        ]);

        $this->db->query('CREATE INDEX idx_orders_voucher_id ON orders (voucher_id)');
        $this->db->query(
            'ALTER TABLE orders ADD CONSTRAINT fk_orders_voucher_id FOREIGN KEY (voucher_id) REFERENCES vouchers (id) ON DELETE SET NULL ON UPDATE CASCADE',
        );
    }

    public function down(): void
    {
        $this->forge->dropForeignKey('orders', 'fk_orders_voucher_id');
        $this->db->query('DROP INDEX idx_orders_voucher_id ON orders');
        $this->forge->dropColumn('orders', 'voucher_id');
        $this->forge->dropTable('vouchers', true);
    }
}
