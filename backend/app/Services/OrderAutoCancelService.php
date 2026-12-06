<?php

declare(strict_types=1);

namespace App\Services;

use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class OrderAutoCancelService
{
    private OrderPaymentService $orderPaymentService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?OrderPaymentService $orderPaymentService = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                      = $db ?? db_connect();
        $this->orderPaymentService = $orderPaymentService ?? Services::orderPaymentService();
        $this->db                  = $conn;
    }

    /**
     * Memindai dan membatalkan pesanan `pending_payment` yang melewati batas 1 jam secara terisolasi per order.
     *
     * @return array{
     *     scanned: int,
     *     cancelled: int,
     *     skipped: int,
     *     failed: int,
     *     cancelled_order_ids: list<int>,
     *     errors: list<string>
     * }
     */
    public function cancelExpiredOrders(int $limit = 100, ?DateTimeImmutable $nowUtc = null): array
    {
        $safeLimit   = max(1, min(500, $limit));
        $resolvedNow = $nowUtc !== null
            ? $nowUtc->setTimezone(new DateTimeZone('UTC'))
            : new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $resolvedNow->format('Y-m-d H:i:s');

        $rows = $this->db->table('orders')
            ->select('id')
            ->where('status', 'pending_payment')
            ->where('expires_at <=', $nowSql)
            ->orderBy('expires_at', 'ASC')
            ->orderBy('id', 'ASC')
            ->limit($safeLimit)
            ->get()
            ->getResultArray();

        $cancelledIds = [];
        $errors       = [];
        $skipped      = 0;

        foreach ($rows as $row) {
            $orderId = (int) $row['id'];
            try {
                $outcome = $this->orderPaymentService->expireUnpaidOrderWithOutcome($orderId, $resolvedNow);
                if ($outcome['expired_now']) {
                    $cancelledIds[] = $orderId;
                } else {
                    $skipped++;
                }
            } catch (Throwable $e) {
                $msg      = "Gagal auto-cancel order #{$orderId}: {$e->getMessage()}";
                $errors[] = $msg;
                log_message('error', $msg);
            }
        }

        return [
            'scanned'             => count($rows),
            'cancelled'           => count($cancelledIds),
            'skipped'             => $skipped,
            'failed'              => count($errors),
            'cancelled_order_ids' => $cancelledIds,
            'errors'              => $errors,
        ];
    }
}
