<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class AddMidtransAttemptToOrders extends Migration
{
    public function up(): void
    {
        $this->db->resetDataCache();
        if (! $this->db->tableExists('orders')) {
            return;
        }

        $columns = [];
        if (! $this->db->fieldExists('midtrans_order_id', 'orders')) {
            $columns['midtrans_order_id'] = [
                'type'       => 'VARCHAR',
                'constraint' => 60,
                'null'       => true,
                'after'      => 'order_code',
            ];
        }
        if (! $this->db->fieldExists('payment_attempt', 'orders')) {
            $columns['payment_attempt'] = [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 0,
                'after'    => 'midtrans_order_id',
            ];
        }

        if ($columns !== []) {
            $this->forge->addColumn('orders', $columns);
            $this->db->resetDataCache();
        }

        $indexExists = $this->db
            ->query("SHOW INDEX FROM orders WHERE Key_name = 'idx_orders_midtrans_order_id'")
            ->getResultArray();
        if ($indexExists === []) {
            $this->db->query('CREATE INDEX idx_orders_midtrans_order_id ON orders (midtrans_order_id)');
        }
    }

    public function down(): void
    {
        $this->db->resetDataCache();
        if (! $this->db->tableExists('orders')) {
            return;
        }

        $indexExists = $this->db
            ->query("SHOW INDEX FROM orders WHERE Key_name = 'idx_orders_midtrans_order_id'")
            ->getResultArray();
        if ($indexExists !== []) {
            $this->db->query('DROP INDEX idx_orders_midtrans_order_id ON orders');
        }

        $toDrop = [];
        foreach (['midtrans_order_id', 'payment_attempt'] as $col) {
            if ($this->db->fieldExists($col, 'orders')) {
                $toDrop[] = $col;
            }
        }
        if ($toDrop !== []) {
            $this->forge->dropColumn('orders', $toDrop);
            $this->db->resetDataCache();
        }
    }
}
