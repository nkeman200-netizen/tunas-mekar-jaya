<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class AddOrdersPaymentReportIndex extends Migration
{
    public function up(): void
    {
        $this->db->resetDataCache();
        if (! $this->db->tableExists('orders')) {
            return;
        }

        $indexExists = $this->db
            ->query("SHOW INDEX FROM orders WHERE Key_name = 'idx_orders_payment_paid_at'")
            ->getResultArray();

        if ($indexExists === []) {
            $this->db->query('CREATE INDEX idx_orders_payment_paid_at ON orders (payment_status, paid_at)');
        }
    }

    public function down(): void
    {
        $this->db->resetDataCache();
        if (! $this->db->tableExists('orders')) {
            return;
        }

        $indexExists = $this->db
            ->query("SHOW INDEX FROM orders WHERE Key_name = 'idx_orders_payment_paid_at'")
            ->getResultArray();

        if ($indexExists !== []) {
            $this->db->query('DROP INDEX idx_orders_payment_paid_at ON orders');
        }
    }
}
