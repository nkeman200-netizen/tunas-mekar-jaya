<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\OrderDto;
use App\Exceptions\ApiDomainException;
use App\Services\Notification\NotificationService;
use App\Services\Support\OrderQuerySupport;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class OrderCancellationService
{
    private const DEFAULT_PENDING_CANCEL_REASON = 'Dibatalkan oleh pelanggan sebelum pembayaran.';
    private const EXPIRED_CANCEL_REASON         = 'Melewati batas waktu pembayaran 1 jam.';

    /** @var list<string> */
    private const ALLOWED_OWNER_TABS = [
        'pending',
        'approved_refund_pending',
        'refund_completed',
        'all',
    ];

    private OrderPaymentService $orderPaymentService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private NotificationService $notificationService;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?OrderPaymentService $orderPaymentService = null,
        ?BaseConnection $db = null,
        ?NotificationService $notificationService = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                      = $db ?? db_connect();
        $this->orderPaymentService = $orderPaymentService ?? Services::orderPaymentService();
        $this->db                  = $conn;
        $this->notificationService = $notificationService ?? Services::notificationService();
    }

    /**
     * Membatalkan pesanan pelanggan:
     * - pending_payment sebelum expired -> batal instan + pulihkan stok
     * - pending_payment sudah expired -> expire atomik + 409 ORDER_PAYMENT_EXPIRED
     * - processing (paid) -> ajukan batal ber-alasan (cancel_requested)
     *
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function cancelCustomerOrder(int $userId, int $orderId, array $payload): array
    {
        $cleanReason = $this->sanitizeOptionalReason($payload);
        $notifEvent  = null;

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            $locked = $this->lockOrderRow($orderId);
            if ($locked === null || (int) $locked['user_id'] !== $userId) {
                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            $nowUtc = new DateTimeImmutable('now', new DateTimeZone('UTC'));
            $nowSql = $nowUtc->format('Y-m-d H:i:s');
            $status = (string) $locked['status'];

            if ($status === 'pending_payment') {
                if (OrderQuerySupport::isExpired($locked, $nowUtc)) {
                    $restoredAt = $this->orderPaymentService->restoreLockedOrderStock($locked, $nowSql);
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'status'              => 'cancelled',
                        'payment_status'      => 'expired',
                        'refund_status'       => null,
                        'cancelled_at'        => $locked['cancelled_at'] ?? $nowSql,
                        'cancellation_reason' => $locked['cancellation_reason'] ?? self::EXPIRED_CANCEL_REASON,
                        'stock_restored_at'   => $restoredAt,
                        'updated_at'          => $nowSql,
                    ]);
                    $this->commitOrThrow();
                    $txActive   = false;
                    $expiredRow = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
                    if (is_array($expiredRow)) {
                        $this->notificationService->dispatchOrderEvent('order_expired', $expiredRow);
                    }

                    throw new ApiDomainException(
                        'ORDER_PAYMENT_EXPIRED',
                        'Batas waktu pembayaran telah berakhir dan pesanan dibatalkan otomatis.',
                        409,
                    );
                }

                $restoredAt  = $this->orderPaymentService->restoreLockedOrderStock($locked, $nowSql);
                $finalReason = $cleanReason !== '' ? $cleanReason : self::DEFAULT_PENDING_CANCEL_REASON;

                $this->db->table('orders')->where('id', $orderId)->update([
                    'status'              => 'cancelled',
                    'payment_status'      => 'cancelled',
                    'refund_status'       => null,
                    'cancelled_at'        => $nowSql,
                    'cancellation_reason' => $finalReason,
                    'stock_restored_at'   => $restoredAt,
                    'updated_at'          => $nowSql,
                ]);
                $notifEvent = 'order_cancelled';
            } elseif ($status === 'processing' && ($locked['payment_status'] ?? '') === 'paid') {
                // Validasi wajib isi dilakukan setelah FOR UPDATE untuk mencegah TOCTOU bila baru dibayar
                if ($cleanReason === '') {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Data pengajuan pembatalan tidak valid.',
                        422,
                        ['reason' => 'Alasan pembatalan wajib diisi minimal 5 karakter.'],
                    );
                }

                $this->db->table('orders')->where('id', $orderId)->update([
                    'status'                    => 'cancel_requested',
                    'cancellation_reason'       => $cleanReason,
                    'cancellation_requested_at' => $nowSql,
                    'cancellation_reviewed_by'  => null,
                    'cancellation_reviewed_at'  => null,
                    'updated_at'                => $nowSql,
                ]);
                $notifEvent = 'cancellation_requested';
            } else {
                throw new ApiDomainException(
                    'ORDER_NOT_CANCELABLE',
                    'Pesanan pada status saat ini tidak dapat dibatalkan oleh pelanggan.',
                    409,
                );
            }

            $this->commitOrThrow();
            $txActive = false;
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->rollbackSafely();
            }

            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->rollbackSafely();
            }
            log_message('error', 'OrderCancellationService::cancelCustomerOrder failed: ' . $e->getMessage());

            throw new ApiDomainException(
                'ORDER_CANCELLATION_FAILED',
                'Terjadi kesalahan saat memproses pembatalan pesanan.',
                500,
            );
        }

        $fresh = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if (! is_array($fresh)) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        if ($notifEvent !== null) {
            $this->notificationService->dispatchOrderEvent($notifEvent, $fresh);
        }

        $itemsMap = OrderQuerySupport::loadOrderItemsMap($this->db, [$fresh]);

        return OrderDto::fromRows($fresh, $itemsMap[$orderId] ?? []);
    }

    /**
     * Daftar antrean pengajuan pembatalan dan pelacakan refund eksklusif Owner.
     *
     * @param array<string, mixed> $query
     *
     * @return array{
     *     items: list<array<string, mixed>>,
     *     page: int,
     *     per_page: int,
     *     total: int
     * }
     */
    public function listOwnerCancellations(array $query = []): array
    {
        $parsed = OrderQuerySupport::parseListQuery(
            $query,
            self::ALLOWED_OWNER_TABS,
            'Parameter filter pembatalan & refund tidak valid.',
            'pending',
        );

        $builder = $this->db->table('orders o')
            ->select('o.*, u.name AS customer_name, u.email AS customer_email, u.phone AS customer_phone')
            ->join('users u', 'u.id = o.user_id', 'left');

        $this->applyOwnerTabFilter($builder, $parsed['tab']);
        OrderQuerySupport::applySearchFilter(
            $builder,
            $this->db,
            $parsed['q'],
            ['o.order_code', 'o.tracking_number', 'o.shipping_recipient_name', 'u.name', 'u.email'],
            'o.id',
        );

        $total = $builder->countAllResults(false);
        $rows  = $builder->orderBy('o.updated_at', 'DESC')
            ->orderBy('o.id', 'DESC')
            ->limit($parsed['per_page'], ($parsed['page'] - 1) * $parsed['per_page'])
            ->get()
            ->getResultArray();

        $itemsMap = OrderQuerySupport::loadOrderItemsMap($this->db, $rows);
        $items    = array_map(
            static fn (array $row): array => OrderDto::fromRows(
                $row,
                $itemsMap[(int) $row['id']] ?? [],
                OrderQuerySupport::extractCustomerSummary($row),
            ),
            $rows,
        );

        return [
            'items'    => $items,
            'page'     => $parsed['page'],
            'per_page' => $parsed['per_page'],
            'total'    => $total,
        ];
    }

    /**
     * Owner menyetujui pengajuan batal -> cancelled, stok pulih 1x, refund_status pending (kecuali sudah completed).
     *
     * @return array<string, mixed>
     */
    public function approveCancellation(int $ownerId, int $orderId): array
    {
        $dto = $this->runOwnerOrderTransition($orderId, function (array $locked, string $nowSql) use ($ownerId, $orderId): void {
            if (($locked['status'] ?? '') !== 'cancel_requested' || ($locked['payment_status'] ?? '') !== 'paid') {
                throw new ApiDomainException(
                    'INVALID_ORDER_STATUS_TRANSITION',
                    'Hanya pengajuan pembatalan yang sedang menunggu persetujuan yang dapat disetujui.',
                    409,
                );
            }

            $restoredAt   = $this->orderPaymentService->restoreLockedOrderStock($locked, $nowSql);
            $refundStatus = ($locked['refund_status'] ?? null) !== null ? (string) $locked['refund_status'] : 'pending';

            $this->db->table('orders')->where('id', $orderId)->update([
                'status'                   => 'cancelled',
                'cancelled_at'             => $locked['cancelled_at'] ?? $nowSql,
                'refund_status'            => $refundStatus,
                'stock_restored_at'        => $restoredAt,
                'cancellation_reviewed_by' => $ownerId,
                'cancellation_reviewed_at' => $nowSql,
                'updated_at'               => $nowSql,
            ]);
        }, 'approveCancellation', 'OWNER_DECISION_FAILED');

        $rawOrder = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if (is_array($rawOrder)) {
            $this->notificationService->dispatchOrderEvent('cancellation_approved', $rawOrder);
        }

        return $dto;
    }

    /**
     * Owner menolak pengajuan batal -> kembali ke processing tanpa memulihkan stok.
     *
     * @return array<string, mixed>
     */
    public function rejectCancellation(int $ownerId, int $orderId): array
    {
        $dto = $this->runOwnerOrderTransition($orderId, function (array $locked, string $nowSql) use ($ownerId, $orderId): void {
            if (($locked['status'] ?? '') !== 'cancel_requested' || ($locked['payment_status'] ?? '') !== 'paid') {
                throw new ApiDomainException(
                    'INVALID_ORDER_STATUS_TRANSITION',
                    'Hanya pengajuan pembatalan yang sedang menunggu persetujuan yang dapat ditolak.',
                    409,
                );
            }

            $this->db->table('orders')->where('id', $orderId)->update([
                'status'                   => 'processing',
                'cancellation_reviewed_by' => $ownerId,
                'cancellation_reviewed_at' => $nowSql,
                'updated_at'               => $nowSql,
            ]);
        }, 'rejectCancellation', 'OWNER_DECISION_FAILED');

        $rawOrder = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if (is_array($rawOrder)) {
            $this->notificationService->dispatchOrderEvent('cancellation_rejected', $rawOrder);
        }

        return $dto;
    }

    /**
     * Owner menandai refund selesai (`pending` -> `completed`).
     *
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function updateRefundStatus(int $ownerId, int $orderId, array $payload): array
    {
        $target = $payload['refund_status'] ?? null;
        if (! is_string($target) || trim($target) !== 'completed') {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Data pembaruan status refund tidak valid.',
                422,
                ['refund_status' => 'Status refund hanya dapat diperbarui menjadi completed.'],
            );
        }

        $dto = $this->runOwnerOrderTransition($orderId, function (array $locked, string $nowSql) use ($ownerId, $orderId): void {
            if (($locked['status'] ?? '') !== 'cancelled' || ($locked['payment_status'] ?? '') !== 'paid') {
                throw new ApiDomainException(
                    'INVALID_ORDER_STATUS_TRANSITION',
                    'Status refund hanya berlaku untuk pesanan berbayar yang telah dibatalkan.',
                    409,
                );
            }

            $currentRefund = $locked['refund_status'] ?? null;
            if ($currentRefund === 'completed') {
                throw new ApiDomainException(
                    'REFUND_ALREADY_COMPLETED',
                    'Status refund pesanan ini sudah ditandai selesai sebelumnya.',
                    409,
                );
            }

            if ($currentRefund !== 'pending') {
                throw new ApiDomainException(
                    'INVALID_ORDER_STATUS_TRANSITION',
                    'Pesanan ini tidak berada dalam status menunggu refund.',
                    409,
                );
            }

            $this->db->table('orders')->where('id', $orderId)->update([
                'refund_status'            => 'completed',
                'cancellation_reviewed_by' => ($locked['cancellation_reviewed_by'] ?? null) ?? $ownerId,
                'cancellation_reviewed_at' => ($locked['cancellation_reviewed_at'] ?? null) ?? $nowSql,
                'updated_at'               => $nowSql,
            ]);
        }, 'updateRefundStatus', 'REFUND_UPDATE_FAILED');

        $rawOrder = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if (is_array($rawOrder)) {
            $this->notificationService->dispatchOrderEvent('refund_completed', $rawOrder);
        }

        return $dto;
    }

    /**
     * @param callable(array<string, mixed>, string): void $mutator
     *
     * @return array<string, mixed>
     */
    private function runOwnerOrderTransition(
        int $orderId,
        callable $mutator,
        string $operation,
        string $failureErrorCode,
    ): array {
        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            $locked = $this->lockOrderRow($orderId);
            if ($locked === null) {
                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            $nowSql = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
            $mutator($locked, $nowSql);
            $this->commitOrThrow();
            $txActive = false;
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->rollbackSafely();
            }

            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->rollbackSafely();
            }
            log_message('error', "OrderCancellationService::{$operation} failed: " . $e->getMessage());

            throw new ApiDomainException(
                $failureErrorCode,
                'Terjadi kesalahan saat memperbarui status pembatalan atau refund pesanan.',
                500,
            );
        }

        return $this->loadOrderWithCustomerDto($orderId);
    }

    /**
     * @return array<string, mixed>
     */
    private function loadOrderWithCustomerDto(int $orderId): array
    {
        $row = $this->db->table('orders o')
            ->select('o.*, u.name AS customer_name, u.email AS customer_email, u.phone AS customer_phone')
            ->join('users u', 'u.id = o.user_id', 'left')
            ->where('o.id', $orderId)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $itemsMap = OrderQuerySupport::loadOrderItemsMap($this->db, [$row]);

        return OrderDto::fromRows(
            $row,
            $itemsMap[$orderId] ?? [],
            OrderQuerySupport::extractCustomerSummary($row),
        );
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function sanitizeOptionalReason(array $payload): string
    {
        if (! array_key_exists('reason', $payload) || $payload['reason'] === null) {
            return '';
        }

        if (! is_string($payload['reason'])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Data pengajuan pembatalan tidak valid.',
                422,
                ['reason' => 'Alasan pembatalan harus berupa teks.'],
            );
        }

        $stripped = preg_replace('/[\x00-\x1F\x7F]/u', ' ', $payload['reason']);
        $collapsed = preg_replace('/\s+/u', ' ', is_string($stripped) ? $stripped : '');
        $clean     = trim(is_string($collapsed) ? $collapsed : '');

        if ($clean === '') {
            return '';
        }

        $len = mb_strlen($clean, 'UTF-8');
        if ($len < 5 || $len > 255) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Data pengajuan pembatalan tidak valid.',
                422,
                ['reason' => 'Alasan pembatalan harus terdiri dari 5 hingga 255 karakter.'],
            );
        }

        return $clean;
    }

    private function applyOwnerTabFilter(object $builder, string $tab): void
    {
        switch ($tab) {
            case 'pending':
                $builder->where('o.status', 'cancel_requested');
                break;
            case 'approved_refund_pending':
                $builder->where('o.status', 'cancelled')
                    ->where('o.payment_status', 'paid')
                    ->where('o.refund_status', 'pending');
                break;
            case 'refund_completed':
                $builder->where('o.status', 'cancelled')
                    ->where('o.payment_status', 'paid')
                    ->where('o.refund_status', 'completed');
                break;
            case 'all':
            default:
                $builder->groupStart()
                    ->where('o.status', 'cancel_requested')
                    ->orGroupStart()
                        ->where('o.status', 'cancelled')
                        ->where('o.payment_status', 'paid')
                        ->whereIn('o.refund_status', ['pending', 'completed'])
                    ->groupEnd()
                    ->groupEnd();
                break;
        }
    }

    /**
     * @return array<string, mixed>|null
     */
    private function lockOrderRow(int $orderId): ?array
    {
        $row = $this->db->query(
            'SELECT * FROM orders WHERE id = ? FOR UPDATE',
            [$orderId],
        )->getRowArray();

        return is_array($row) ? $row : null;
    }

    private function commitOrThrow(): void
    {
        if ($this->db->transStatus() === false) {
            throw new \RuntimeException('Transaksi database pembatalan gagal sebelum commit.');
        }

        $this->db->transCommit();
    }

    private function rollbackSafely(): void
    {
        if ($this->db->transDepth > 0) {
            $this->db->transRollback();
        }
    }
}
