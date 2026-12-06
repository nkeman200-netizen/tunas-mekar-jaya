<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateCartAndOrderTables extends Migration
{
    public function up(): void
    {
        // 1. cart_items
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
            'product_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'quantity' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 1,
            ],
            'created_at' => [
                'type' => 'DATETIME',
            ],
            'updated_at' => [
                'type' => 'DATETIME',
            ],
        ]);
        $this->forge->addPrimaryKey('id');
        $this->forge->addUniqueKey(['user_id', 'product_id'], 'uk_cart_items_user_product');
        $this->forge->addKey(['user_id', 'updated_at'], false, false, 'idx_cart_items_user_updated');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'CASCADE', 'CASCADE', 'fk_cart_items_user');
        $this->forge->addForeignKey('product_id', 'products', 'id', 'CASCADE', 'CASCADE', 'fk_cart_items_product');
        $this->forge->createTable('cart_items', true, ['ENGINE' => 'InnoDB']);

        // 2. orders (future-proof untuk E2-S4 s/d E2-S8)
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'order_code' => [
                'type'       => 'VARCHAR',
                'constraint' => 40,
            ],
            'user_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'fulfillment_method' => [
                'type'       => 'VARCHAR',
                'constraint' => 20,
            ],
            'status' => [
                'type'       => 'VARCHAR',
                'constraint' => 32,
                'default'    => 'pending_payment',
            ],
            'payment_status' => [
                'type'       => 'VARCHAR',
                'constraint' => 32,
                'default'    => 'unpaid',
            ],
            'refund_status' => [
                'type'       => 'VARCHAR',
                'constraint' => 32,
                'null'       => true,
            ],
            'subtotal' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'shipping_cost' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'protective_packaging_fee' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'discount_amount' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'voucher_code' => [
                'type'       => 'VARCHAR',
                'constraint' => 50,
                'null'       => true,
            ],
            'total_amount' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'total_weight_grams' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'courier_code' => [
                'type'       => 'VARCHAR',
                'constraint' => 30,
                'null'       => true,
            ],
            'courier_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 80,
                'null'       => true,
            ],
            'courier_service' => [
                'type'       => 'VARCHAR',
                'constraint' => 60,
                'null'       => true,
            ],
            'courier_etd' => [
                'type'       => 'VARCHAR',
                'constraint' => 40,
                'null'       => true,
            ],
            'tracking_number' => [
                'type'       => 'VARCHAR',
                'constraint' => 100,
                'null'       => true,
            ],
            'shipping_recipient_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
                'null'       => true,
            ],
            'shipping_recipient_phone' => [
                'type'       => 'VARCHAR',
                'constraint' => 20,
                'null'       => true,
            ],
            'shipping_province_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'shipping_province_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
                'null'       => true,
            ],
            'shipping_city_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'shipping_city_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
                'null'       => true,
            ],
            'shipping_subdistrict_id' => [
                'type'     => 'INT',
                'unsigned' => true,
                'null'     => true,
            ],
            'shipping_subdistrict_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
                'null'       => true,
            ],
            'shipping_postal_code' => [
                'type'       => 'VARCHAR',
                'constraint' => 10,
                'null'       => true,
            ],
            'shipping_full_address' => [
                'type' => 'TEXT',
                'null' => true,
            ],
            'handling_notes' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'snap_token' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'snap_redirect_url' => [
                'type'       => 'VARCHAR',
                'constraint' => 512,
                'null'       => true,
            ],
            'midtrans_transaction_id' => [
                'type'       => 'VARCHAR',
                'constraint' => 100,
                'null'       => true,
            ],
            'payment_type' => [
                'type'       => 'VARCHAR',
                'constraint' => 50,
                'null'       => true,
            ],
            'expires_at' => [
                'type' => 'DATETIME',
            ],
            'paid_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'shipped_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'completed_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'cancelled_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'cancellation_reason' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'cancellation_requested_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'cancellation_reviewed_by' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
            ],
            'cancellation_reviewed_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'stock_restored_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'created_at' => [
                'type' => 'DATETIME',
            ],
            'updated_at' => [
                'type' => 'DATETIME',
            ],
        ]);
        $this->forge->addPrimaryKey('id');
        $this->forge->addUniqueKey('order_code', 'uk_orders_code');
        $this->forge->addKey(['user_id', 'status', 'created_at'], false, false, 'idx_orders_user_status');
        $this->forge->addKey(['status', 'expires_at'], false, false, 'idx_orders_status_expires');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'RESTRICT', 'CASCADE', 'fk_orders_user');
        $this->forge->createTable('orders', true, ['ENGINE' => 'InnoDB']);

        // 3. order_items
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'order_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'product_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'product_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 160,
            ],
            'product_slug' => [
                'type'       => 'VARCHAR',
                'constraint' => 180,
            ],
            'product_image_url' => [
                'type'       => 'VARCHAR',
                'constraint' => 512,
                'null'       => true,
            ],
            'unit_price' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'weight_grams' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'butuh_kemasan_protektif' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 0,
            ],
            'packaging_fee_per_unit' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'quantity' => [
                'type'     => 'INT',
                'unsigned' => true,
            ],
            'line_subtotal' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'line_packaging_fee' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'created_at' => [
                'type' => 'DATETIME',
            ],
        ]);
        $this->forge->addPrimaryKey('id');
        $this->forge->addKey('order_id', false, false, 'idx_order_items_order');
        $this->forge->addForeignKey('order_id', 'orders', 'id', 'CASCADE', 'CASCADE', 'fk_order_items_order');
        $this->forge->addForeignKey('product_id', 'products', 'id', 'RESTRICT', 'CASCADE', 'fk_order_items_product');
        $this->forge->createTable('order_items', true, ['ENGINE' => 'InnoDB']);
    }

    public function down(): void
    {
        $this->forge->dropTable('order_items', true);
        $this->forge->dropTable('orders', true);
        $this->forge->dropTable('cart_items', true);
    }
}
