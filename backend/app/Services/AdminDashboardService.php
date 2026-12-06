<?php

declare(strict_types=1);

namespace App\Services;

use CodeIgniter\Database\BaseConnection;
use Config\Database;

final class AdminDashboardService
{
    public const LOW_STOCK_THRESHOLD = 5;
    public const LOW_STOCK_LIMIT     = 5;

    private BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? Database::connect();
    }

    /**
     * @return array<string, mixed>
     */
    public function getSummary(): array
    {
        // Single-pass aggregate query langsung pada tabel products (tanpa soft-delete filter otomatis Model)
        $catalogRow = $this->db->query(
            'SELECT
                COALESCE(SUM(CASE WHEN deleted_at IS NULL AND is_active = 1 THEN 1 ELSE 0 END), 0) AS active_products_count,
                COALESCE(SUM(CASE WHEN deleted_at IS NULL AND is_active = 1 AND stock <= ? THEN 1 ELSE 0 END), 0) AS low_stock_products_count,
                COALESCE(SUM(CASE WHEN deleted_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS archived_products_count
             FROM products',
            [self::LOW_STOCK_THRESHOLD],
        )->getRowArray();

        $lowStockRows = $this->db->table('products p')
            ->select('p.id, p.name, p.stock, p.price, c.name AS category_name')
            ->join('categories c', 'c.id = p.category_id', 'left')
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('p.stock <=', self::LOW_STOCK_THRESHOLD)
            ->orderBy('p.stock', 'ASC')
            ->orderBy('p.id', 'ASC')
            ->limit(self::LOW_STOCK_LIMIT)
            ->get()
            ->getResultArray();

        $lowStockProducts = array_map(
            static fn (array $row): array => [
                'id'            => (int) $row['id'],
                'name'          => (string) $row['name'],
                'category_name' => $row['category_name'] !== null ? (string) $row['category_name'] : null,
                'stock'         => (int) $row['stock'],
                'price'         => (int) $row['price'],
            ],
            $lowStockRows,
        );

        $staffRow = $this->db->query(
            "SELECT COUNT(*) AS cnt FROM users WHERE role = 'staff' AND is_active = 1",
        )->getRowArray();

        $ordersMetrics = $this->resolveOrdersMetrics();

        return [
            'today_orders_count'                  => $ordersMetrics['today_orders_count'],
            'pending_process_orders_count'        => $ordersMetrics['pending_process_orders_count'],
            'pending_cancellation_requests_count' => $ordersMetrics['pending_cancellation_requests_count'],
            'orders_module_ready'                 => $ordersMetrics['orders_module_ready'],
            'active_products_count'               => (int) ($catalogRow['active_products_count'] ?? 0),
            'low_stock_products_count'            => (int) ($catalogRow['low_stock_products_count'] ?? 0),
            'archived_products_count'             => (int) ($catalogRow['archived_products_count'] ?? 0),
            'active_staff_count'                  => (int) ($staffRow['cnt'] ?? 0),
            'low_stock_products'                  => $lowStockProducts,
        ];
    }

    /**
     * Forward-compatible terhadap Epik E2-S4 (tabel orders belum tersedia pada baseline E2-S2).
     *
     * @return array{
     *     orders_module_ready: bool,
     *     today_orders_count: int,
     *     pending_process_orders_count: int,
     *     pending_cancellation_requests_count: int
     * }
     */
    private function resolveOrdersMetrics(): array
    {
        if (! $this->db->tableExists('orders')) {
            return [
                'orders_module_ready'                 => false,
                'today_orders_count'                  => 0,
                'pending_process_orders_count'        => 0,
                'pending_cancellation_requests_count' => 0,
            ];
        }

        $todayStart = date('Y-m-d 00:00:00');
        $row        = $this->db->query(
            "SELECT
                COALESCE(SUM(CASE WHEN created_at >= ? THEN 1 ELSE 0 END), 0) AS today_cnt,
                COALESCE(SUM(CASE WHEN status = 'processing' THEN 1 ELSE 0 END), 0) AS pending_process_cnt,
                COALESCE(SUM(CASE WHEN status = 'cancel_requested' THEN 1 ELSE 0 END), 0) AS cancel_req_cnt
             FROM orders",
            [$todayStart],
        )->getRowArray();

        return [
            'orders_module_ready'                 => true,
            'today_orders_count'                  => (int) ($row['today_cnt'] ?? 0),
            'pending_process_orders_count'        => (int) ($row['pending_process_cnt'] ?? 0),
            'pending_cancellation_requests_count' => (int) ($row['cancel_req_cnt'] ?? 0),
        ];
    }
}
