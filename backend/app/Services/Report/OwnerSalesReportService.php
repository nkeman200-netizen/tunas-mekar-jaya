<?php

declare(strict_types=1);

namespace App\Services\Report;

use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use Config\Database;
use DateTimeImmutable;
use DateTimeZone;

final class OwnerSalesReportService
{
    public const MAX_CUSTOM_DAYS = 90;
    public const TOP_PRODUCTS_LIMIT = 5;

    /** @var list<string> */
    private const ALLOWED_PERIODS = ['today', '7d', '30d', 'month', 'custom'];

    private BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? Database::connect();
    }

    /**
     * @param array<string, mixed> $query
     * @return array<string, mixed>
     */
    public function getSalesReport(array $query, ?DateTimeImmutable $nowUtc = null): array
    {
        [$period, $startWib, $endWib] = $this->resolvePeriodWindow($query, $nowUtc);

        $utcTz          = new DateTimeZone('UTC');
        $startUtcSql    = $startWib->setTimezone($utcTz)->format('Y-m-d H:i:s');
        $endExclusiveSql = $endWib
            ->modify('+1 day')
            ->setTime(0, 0, 0)
            ->setTimezone($utcTz)
            ->format('Y-m-d H:i:s');

        $summary        = $this->fetchSummary($startUtcSql, $endExclusiveSql);
        $topProducts    = $this->fetchTopProducts($startUtcSql, $endExclusiveSql);
        $dailyBreakdown = $this->fetchDailyBreakdown($startWib, $endWib, $startUtcSql, $endExclusiveSql);

        return [
            'period'          => $period,
            'start_date'      => $startWib->format('Y-m-d'),
            'end_date'        => $endWib->format('Y-m-d'),
            'timezone'        => 'Asia/Jakarta',
            'currency'        => 'IDR',
            'summary'         => $summary,
            'top_products'    => $topProducts,
            'daily_breakdown' => $dailyBreakdown,
        ];
    }

    /**
     * @param array<string, mixed> $query
     * @return array{0: string, 1: DateTimeImmutable, 2: DateTimeImmutable}
     */
    private function resolvePeriodWindow(array $query, ?DateTimeImmutable $nowUtc): array
    {
        $errors = [];

        $rawPeriod    = $query['period'] ?? null;
        $rawStartDate = $query['start_date'] ?? null;
        $rawEndDate   = $query['end_date'] ?? null;

        if ($rawPeriod !== null && ! is_string($rawPeriod)) {
            $errors['period'] = 'Parameter period harus berupa string yang valid.';
        }
        if ($rawStartDate !== null && ! is_string($rawStartDate)) {
            $errors['start_date'] = 'Parameter start_date harus berupa tanggal YYYY-MM-DD.';
        }
        if ($rawEndDate !== null && ! is_string($rawEndDate)) {
            $errors['end_date'] = 'Parameter end_date harus berupa tanggal YYYY-MM-DD.';
        }
        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter laporan tidak valid.', 422, $errors);
        }

        $period = trim((string) ($rawPeriod ?? ''));
        if ($period === '') {
            $period = '30d';
        }
        if (! in_array($period, self::ALLOWED_PERIODS, true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Periode laporan tidak didukung.',
                422,
                ['period' => 'Periode harus bernilai today, 7d, 30d, month, atau custom.'],
            );
        }

        $wibTz       = new DateTimeZone('Asia/Jakarta');
        $utcTz       = new DateTimeZone('UTC');
        $baseUtc     = $nowUtc ?? new DateTimeImmutable('now', $utcTz);
        $nowWib      = $baseUtc->setTimezone($wibTz);
        $todayStart  = $nowWib->setTime(0, 0, 0);

        $hasStart = is_string($rawStartDate) && trim($rawStartDate) !== '';
        $hasEnd   = is_string($rawEndDate) && trim($rawEndDate) !== '';

        if ($period !== 'custom') {
            if ($hasStart || $hasEnd) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Tanggal custom hanya berlaku jika period bernilai custom.',
                    422,
                    ['period' => 'Gunakan period=custom saat menyertakan start_date dan end_date.'],
                );
            }

            return match ($period) {
                'today' => ['today', $todayStart, $todayStart],
                '7d'    => ['7d', $todayStart->modify('-6 days'), $todayStart],
                'month' => ['month', $todayStart->modify('first day of this month'), $todayStart],
                default => ['30d', $todayStart->modify('-29 days'), $todayStart],
            };
        }

        $startDate = $this->parseStrictWibDate($rawStartDate, 'start_date', $wibTz, $errors);
        $endDate   = $this->parseStrictWibDate($rawEndDate, 'end_date', $wibTz, $errors);

        if ($startDate !== null && $endDate !== null) {
            if ($startDate > $endDate) {
                $errors['start_date'] = 'Tanggal mulai tidak boleh lebih akhir dari tanggal berakhir.';
            } else {
                $daysDiff = (int) $startDate->diff($endDate)->days;
                if (($daysDiff + 1) > self::MAX_CUSTOM_DAYS) {
                    $errors['end_date'] = 'Rentang tanggal custom maksimal 90 hari.';
                }
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Rentang tanggal custom tidak valid.', 422, $errors);
        }

        return ['custom', $startDate, $endDate];
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseStrictWibDate(
        mixed $raw,
        string $field,
        DateTimeZone $wibTz,
        array &$errors,
    ): ?DateTimeImmutable {
        $trimmed = trim((string) ($raw ?? ''));
        if ($trimmed === '') {
            $errors[$field] = "Field {$field} wajib diisi untuk period=custom.";
            return null;
        }
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $trimmed) !== 1) {
            $errors[$field] = "Field {$field} wajib berformat YYYY-MM-DD.";
            return null;
        }

        $dt         = DateTimeImmutable::createFromFormat('!Y-m-d', $trimmed, $wibTz);
        $parseError = DateTimeImmutable::getLastErrors();
        if (
            $dt === false
            || ($parseError !== false && ($parseError['warning_count'] > 0 || $parseError['error_count'] > 0))
            || $dt->format('Y-m-d') !== $trimmed
        ) {
            $errors[$field] = "Tanggal {$field} tidak valid pada kalender.";
            return null;
        }

        return $dt;
    }

    /**
     * @return array<string, int>
     */
    private function fetchSummary(string $startUtcSql, string $endExclusiveSql): array
    {
        $sql = <<<'SQL'
            SELECT
                COUNT(*) AS paid_orders_count,
                COALESCE(SUM(t.total_amount), 0) AS total_gross_revenue,
                COALESCE(SUM(CASE WHEN t.is_cancelled_or_refunded = 1 THEN 1 ELSE 0 END), 0) AS cancelled_or_refunded_orders_count,
                COALESCE(SUM(CASE WHEN t.is_cancelled_or_refunded = 1 THEN t.total_amount ELSE 0 END), 0) AS refunded_or_cancelled_amount,
                COALESCE(SUM(CASE WHEN t.is_cancelled_or_refunded = 1 AND t.refund_status = 'pending' THEN t.total_amount ELSE 0 END), 0) AS pending_refund_amount,
                COALESCE(SUM(CASE WHEN t.is_cancelled_or_refunded = 1 AND t.refund_status = 'completed' THEN t.total_amount ELSE 0 END), 0) AS completed_refund_amount,
                COALESCE(SUM(CASE WHEN t.is_cancel_requested = 1 THEN 1 ELSE 0 END), 0) AS cancel_requested_orders_count,
                COALESCE(SUM(CASE WHEN t.is_cancel_requested = 1 THEN t.total_amount ELSE 0 END), 0) AS cancel_requested_amount,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN 1 ELSE 0 END), 0) AS net_orders_count,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN t.total_amount ELSE 0 END), 0) AS total_net_revenue,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 AND t.status = 'completed' THEN 1 ELSE 0 END), 0) AS completed_orders_count,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 AND t.status IN ('processing', 'shipped', 'ready_for_pickup') THEN 1 ELSE 0 END), 0) AS in_progress_orders_count,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN t.subtotal ELSE 0 END), 0) AS total_product_subtotal,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN t.shipping_cost ELSE 0 END), 0) AS total_shipping_cost,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN t.protective_packaging_fee ELSE 0 END), 0) AS total_protective_packaging_fee,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 THEN t.discount_amount ELSE 0 END), 0) AS total_voucher_discount,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 AND t.fulfillment_method = 'expedition' THEN 1 ELSE 0 END), 0) AS expedition_orders_count,
                COALESCE(SUM(CASE WHEN t.is_net_order = 1 AND t.fulfillment_method = 'pickup' THEN 1 ELSE 0 END), 0) AS pickup_orders_count
            FROM (
                SELECT
                    o.status,
                    o.refund_status,
                    o.fulfillment_method,
                    o.subtotal,
                    o.shipping_cost,
                    o.protective_packaging_fee,
                    o.discount_amount,
                    o.total_amount,
                    CASE WHEN o.status = 'cancelled' OR o.refund_status IN ('pending', 'completed') THEN 1 ELSE 0 END AS is_cancelled_or_refunded,
                    CASE WHEN o.status = 'cancel_requested' AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed')) THEN 1 ELSE 0 END AS is_cancel_requested,
                    CASE WHEN o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed') AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed')) THEN 1 ELSE 0 END AS is_net_order
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.paid_at >= ?
                  AND o.paid_at < ?
                UNION ALL
                SELECT
                    o.status,
                    o.refund_status,
                    o.fulfillment_method,
                    o.subtotal,
                    o.shipping_cost,
                    o.protective_packaging_fee,
                    o.discount_amount,
                    o.total_amount,
                    CASE WHEN o.status = 'cancelled' OR o.refund_status IN ('pending', 'completed') THEN 1 ELSE 0 END AS is_cancelled_or_refunded,
                    CASE WHEN o.status = 'cancel_requested' AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed')) THEN 1 ELSE 0 END AS is_cancel_requested,
                    CASE WHEN o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed') AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed')) THEN 1 ELSE 0 END AS is_net_order
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.paid_at IS NULL
                  AND o.created_at >= ?
                  AND o.created_at < ?
            ) t
        SQL;

        $row = $this->db->query($sql, [
            $startUtcSql,
            $endExclusiveSql,
            $startUtcSql,
            $endExclusiveSql,
        ])->getRowArray() ?? [];

        $netOrdersCount  = (int) ($row['net_orders_count'] ?? 0);
        $totalNetRevenue = (int) ($row['total_net_revenue'] ?? 0);

        return [
            'total_gross_revenue'                => (int) ($row['total_gross_revenue'] ?? 0),
            'total_net_revenue'                  => $totalNetRevenue,
            'refunded_or_cancelled_amount'       => (int) ($row['refunded_or_cancelled_amount'] ?? 0),
            'pending_refund_amount'              => (int) ($row['pending_refund_amount'] ?? 0),
            'completed_refund_amount'            => (int) ($row['completed_refund_amount'] ?? 0),
            'cancel_requested_amount'            => (int) ($row['cancel_requested_amount'] ?? 0),
            'paid_orders_count'                  => (int) ($row['paid_orders_count'] ?? 0),
            'net_orders_count'                   => $netOrdersCount,
            'completed_orders_count'             => (int) ($row['completed_orders_count'] ?? 0),
            'in_progress_orders_count'           => (int) ($row['in_progress_orders_count'] ?? 0),
            'cancel_requested_orders_count'      => (int) ($row['cancel_requested_orders_count'] ?? 0),
            'cancelled_or_refunded_orders_count' => (int) ($row['cancelled_or_refunded_orders_count'] ?? 0),
            'average_order_value'                => $netOrdersCount > 0 ? intdiv($totalNetRevenue, $netOrdersCount) : 0,
            'total_product_subtotal'             => (int) ($row['total_product_subtotal'] ?? 0),
            'total_shipping_cost'                => (int) ($row['total_shipping_cost'] ?? 0),
            'total_protective_packaging_fee'     => (int) ($row['total_protective_packaging_fee'] ?? 0),
            'total_voucher_discount'             => (int) ($row['total_voucher_discount'] ?? 0),
            'expedition_orders_count'            => (int) ($row['expedition_orders_count'] ?? 0),
            'pickup_orders_count'                => (int) ($row['pickup_orders_count'] ?? 0),
        ];
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function fetchTopProducts(string $startUtcSql, string $endExclusiveSql): array
    {
        $sql = <<<'SQL'
            SELECT
                oi.product_id,
                p.name AS product_name,
                p.slug AS product_slug,
                COALESCE(SUM(oi.quantity), 0) AS total_quantity,
                COALESCE(SUM(oi.line_subtotal), 0) AS total_revenue,
                COUNT(DISTINCT oi.order_id) AS orders_count
            FROM (
                SELECT o.id
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed')
                  AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed'))
                  AND o.paid_at >= ?
                  AND o.paid_at < ?
                UNION ALL
                SELECT o.id
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed')
                  AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed'))
                  AND o.paid_at IS NULL
                  AND o.created_at >= ?
                  AND o.created_at < ?
            ) net_orders
            INNER JOIN order_items oi ON oi.order_id = net_orders.id
            INNER JOIN products p ON p.id = oi.product_id
            GROUP BY oi.product_id, p.name, p.slug
            ORDER BY total_quantity DESC, total_revenue DESC, oi.product_id ASC
            LIMIT ?
        SQL;

        $rows = $this->db->query($sql, [
            $startUtcSql,
            $endExclusiveSql,
            $startUtcSql,
            $endExclusiveSql,
            self::TOP_PRODUCTS_LIMIT,
        ])->getResultArray();

        return array_map(
            static fn (array $r): array => [
                'product_id'     => (int) $r['product_id'],
                'product_name'   => (string) $r['product_name'],
                'product_slug'   => (string) $r['product_slug'],
                'total_quantity' => (int) $r['total_quantity'],
                'total_revenue'  => (int) $r['total_revenue'],
                'orders_count'   => (int) $r['orders_count'],
            ],
            $rows,
        );
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function fetchDailyBreakdown(
        DateTimeImmutable $startWib,
        DateTimeImmutable $endWib,
        string $startUtcSql,
        string $endExclusiveSql,
    ): array {
        $sql = <<<'SQL'
            SELECT
                DATE(DATE_ADD(t.effective_paid_at, INTERVAL 7 HOUR)) AS wib_date,
                COUNT(*) AS orders_count,
                COALESCE(SUM(t.total_amount), 0) AS net_revenue
            FROM (
                SELECT o.paid_at AS effective_paid_at, o.total_amount
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed')
                  AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed'))
                  AND o.paid_at >= ?
                  AND o.paid_at < ?
                UNION ALL
                SELECT o.created_at AS effective_paid_at, o.total_amount
                FROM orders o
                WHERE o.payment_status = 'paid'
                  AND o.status IN ('processing', 'shipped', 'ready_for_pickup', 'completed')
                  AND (o.refund_status IS NULL OR o.refund_status NOT IN ('pending', 'completed'))
                  AND o.paid_at IS NULL
                  AND o.created_at >= ?
                  AND o.created_at < ?
            ) t
            GROUP BY DATE(DATE_ADD(t.effective_paid_at, INTERVAL 7 HOUR))
            ORDER BY wib_date ASC
        SQL;

        $rows = $this->db->query($sql, [
            $startUtcSql,
            $endExclusiveSql,
            $startUtcSql,
            $endExclusiveSql,
        ])->getResultArray();

        $byDate = [];
        foreach ($rows as $row) {
            $dateStr = (string) ($row['wib_date'] ?? '');
            if ($dateStr !== '') {
                $byDate[$dateStr] = [
                    'orders_count' => (int) ($row['orders_count'] ?? 0),
                    'net_revenue'  => (int) ($row['net_revenue'] ?? 0),
                ];
            }
        }

        $result  = [];
        $cursor  = $startWib;
        while ($cursor <= $endWib) {
            $key      = $cursor->format('Y-m-d');
            $metric   = $byDate[$key] ?? ['orders_count' => 0, 'net_revenue' => 0];
            $result[] = [
                'date'         => $key,
                'orders_count' => $metric['orders_count'],
                'net_revenue'  => $metric['net_revenue'],
            ];
            $cursor = $cursor->modify('+1 day');
        }

        return $result;
    }
}
