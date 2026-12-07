<?php

declare(strict_types=1);

namespace App\Services;

use App\DTO\OrderDto;
use App\Exceptions\ApiDomainException;
use App\Services\Notification\NotificationService;
use App\Services\Payment\MidtransGatewayException;
use App\Services\Payment\MidtransGatewayInterface;
use App\Services\Support\OrderQuerySupport;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

class OrderPaymentService
{
    private const MAX_SNAP_ITEM_NAME_LENGTH = 50;
    private const MAX_EXPIRY_MINUTES        = 60;

    private MidtransGatewayInterface $midtransGateway;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private NotificationService $notificationService;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?MidtransGatewayInterface $midtransGateway = null,
        ?BaseConnection $db = null,
        ?NotificationService $notificationService = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                      = $db ?? db_connect();
        $this->midtransGateway     = $midtransGateway ?? Services::midtransGateway();
        $this->db                  = $conn;
        $this->notificationService = $notificationService ?? Services::notificationService();
    }

    /**
     * @return array<string, mixed>
     */
    public function getOrderForCustomer(int $userId, int $orderId): array
    {
        $order = $this->findOwnedOrderOrFail($userId, $orderId);

        if ($order['status'] === 'pending_payment' && $this->isExpired($order)) {
            return $this->expireUnpaidOrderAtomically($orderId);
        }

        return $this->hydrateOrderDto($order);
    }

    /**
     * @return array{
     *     order: array<string, mixed>,
     *     reused: bool,
     *     midtrans_order_id: string,
     *     payment_attempt: int
     * }
     */
    public function createOrGetSnapToken(int $userId, int $orderId): array
    {
        $order = $this->findOwnedOrderOrFail($userId, $orderId);

        if ($order['status'] === 'pending_payment' && $this->isExpired($order)) {
            $this->expireUnpaidOrderAtomically($orderId);

            throw new ApiDomainException(
                'ORDER_PAYMENT_EXPIRED',
                'Batas waktu pembayaran 1 jam telah berakhir dan pesanan dibatalkan otomatis.',
                409,
            );
        }

        if ($order['status'] !== 'pending_payment') {
            if ($order['status'] === 'cancelled' && ($order['payment_status'] ?? '') === 'expired') {
                throw new ApiDomainException(
                    'ORDER_PAYMENT_EXPIRED',
                    'Batas waktu pembayaran 1 jam telah berakhir dan pesanan dibatalkan otomatis.',
                    409,
                );
            }

            throw new ApiDomainException(
                'ORDER_NOT_PAYABLE',
                'Pesanan tidak lagi berada dalam status menunggu pembayaran.',
                409,
            );
        }

        $isFailedAttempt = ($order['payment_status'] ?? 'unpaid') === 'failed';
        $hasActiveToken  = is_string($order['snap_token'] ?? null)
            && trim((string) $order['snap_token']) !== ''
            && is_string($order['snap_redirect_url'] ?? null)
            && trim((string) $order['snap_redirect_url']) !== '';

        if (! $isFailedAttempt && $hasActiveToken) {
            $activeMidtransOrderId = $this->resolveMidtransOrderId($order);

            return [
                'order'             => $this->hydrateOrderDto($order),
                'reused'            => true,
                'midtrans_order_id' => $activeMidtransOrderId,
                'payment_attempt'   => max(1, (int) ($order['payment_attempt'] ?? 1)),
            ];
        }

        $orderCode      = (string) $order['order_code'];
        $currentAttempt = (int) ($order['payment_attempt'] ?? 0);
        if ($isFailedAttempt) {
            $targetAttempt         = max(1, $currentAttempt) + 1;
            $targetMidtransOrderId = $orderCode . '-R' . $targetAttempt;
        } else {
            $targetAttempt         = max(1, $currentAttempt);
            $targetMidtransOrderId = $targetAttempt > 1
                ? $orderCode . '-R' . $targetAttempt
                : $orderCode;
        }

        $items       = $this->loadOrderItems($orderId);
        $user        = $this->db->table('users')->where('id', $userId)->get()->getRowArray();
        $snapPayload = $this->buildSnapPayload($order, $items, is_array($user) ? $user : [], $targetMidtransOrderId);

        try {
            $snapResult = $this->midtransGateway->createSnapTransaction($snapPayload);
        } catch (MidtransGatewayException $e) {
            // Proteksi race double-click paralel & recovery duplicate order_id saat timeout sebelumnya
            if (in_array($e->getStatusCode(), [400, 406, 409], true)) {
                $reloaded = $this->findOwnedOrderOrFail($userId, $orderId);
                if (
                    $reloaded['status'] === 'pending_payment'
                    && ! $this->isExpired($reloaded)
                    && ($reloaded['payment_status'] ?? 'unpaid') !== 'failed'
                    && is_string($reloaded['snap_token'] ?? null)
                    && trim((string) $reloaded['snap_token']) !== ''
                ) {
                    return [
                        'order'             => $this->hydrateOrderDto($reloaded),
                        'reused'            => true,
                        'midtrans_order_id' => $this->resolveMidtransOrderId($reloaded),
                        'payment_attempt'   => max(1, (int) ($reloaded['payment_attempt'] ?? 1)),
                    ];
                }

                // [DECISION #1] Pemulihan otomatis 1x bila snap_token masih null namun order_id bentrok di Midtrans
                if (
                    $reloaded['status'] === 'pending_payment'
                    && ! $this->isExpired($reloaded)
                    && (! is_string($reloaded['snap_token'] ?? null) || trim((string) $reloaded['snap_token']) === '')
                ) {
                    $targetAttempt         = $targetAttempt + 1;
                    $targetMidtransOrderId = $orderCode . '-R' . $targetAttempt;
                    $retryPayload          = $this->buildSnapPayload($order, $items, is_array($user) ? $user : [], $targetMidtransOrderId);
                    try {
                        $snapResult = $this->midtransGateway->createSnapTransaction($retryPayload);
                    } catch (MidtransGatewayException $retryEx) {
                        throw new ApiDomainException('PAYMENT_GATEWAY_ERROR', $retryEx->getMessage(), 502);
                    }
                } else {
                    throw new ApiDomainException('PAYMENT_GATEWAY_ERROR', $e->getMessage(), 502);
                }
            } else {
                throw new ApiDomainException(
                    'PAYMENT_GATEWAY_ERROR',
                    $e->getMessage(),
                    502,
                );
            }
        }

        $nowSql = $this->utcNowSql();
        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $locked = $this->lockOrderRow($orderId);
            if ($locked === null || (int) $locked['user_id'] !== $userId) {
                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            if ($locked['status'] === 'pending_payment' && $this->isExpired($locked)) {
                $this->expireLockedOrderRow($locked, $nowSql);
                if ($this->db->transStatus() === false) {
                    $this->db->transRollback();

                    throw new ApiDomainException('PAYMENT_UPDATE_FAILED', 'Gagal memperbarui status kedaluwarsa pesanan.', 500);
                }
                $this->db->transCommit();
                $expiredOrder = $this->findOrderByIdOrFail($orderId);
                $this->notificationService->dispatchOrderEvent('order_expired', $expiredOrder);

                throw new ApiDomainException(
                    'ORDER_PAYMENT_EXPIRED',
                    'Batas waktu pembayaran 1 jam telah berakhir dan pesanan dibatalkan otomatis.',
                    409,
                );
            }

            if ($locked['status'] !== 'pending_payment') {
                $this->db->transRollback();

                throw new ApiDomainException(
                    'ORDER_NOT_PAYABLE',
                    'Pesanan tidak lagi berada dalam status menunggu pembayaran.',
                    409,
                );
            }

            // Anti Last-Write-Wins saat request paralel sempat lebih dulu menyimpan token valid
            $lockedIsFailed   = ($locked['payment_status'] ?? 'unpaid') === 'failed';
            $lockedHasToken   = is_string($locked['snap_token'] ?? null) && trim((string) $locked['snap_token']) !== '';
            $lockedAttemptNum = (int) ($locked['payment_attempt'] ?? 0);

            if (! $lockedIsFailed && $lockedHasToken && $lockedAttemptNum >= $targetAttempt) {
                $this->db->transCommit();

                return [
                    'order'             => $this->hydrateOrderDto($locked),
                    'reused'            => true,
                    'midtrans_order_id' => $this->resolveMidtransOrderId($locked),
                    'payment_attempt'   => max(1, $lockedAttemptNum),
                ];
            }

            $this->db->table('orders')->where('id', $orderId)->update([
                'midtrans_order_id' => $targetMidtransOrderId,
                'payment_attempt'   => $targetAttempt,
                'snap_token'        => $snapResult['token'],
                'snap_redirect_url' => $snapResult['redirect_url'],
                'payment_status'    => 'unpaid',
                'updated_at'        => $nowSql,
            ]);

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();

                throw new ApiDomainException('PAYMENT_TOKEN_SAVE_FAILED', 'Gagal menyimpan token pembayaran.', 500);
            }

            $updated = $this->findOrderByIdOrFail($orderId);
            $this->db->transCommit();

            return [
                'order'             => $this->hydrateOrderDto($updated),
                'reused'            => false,
                'midtrans_order_id' => $targetMidtransOrderId,
                'payment_attempt'   => $targetAttempt,
            ];
        } catch (Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }
    }

    /**
     * @return array{order: array<string, mixed>, gateway_synced: bool}
     */
    public function syncPaymentStatus(int $userId, int $orderId): array
    {
        $order = $this->findOwnedOrderOrFail($userId, $orderId);

        $canSyncCancelledExpired = $order['status'] === 'cancelled'
            && ($order['payment_status'] ?? '') === 'expired'
            && ($order['refund_status'] ?? null) === null;

        if ($order['status'] !== 'pending_payment' && ! $canSyncCancelledExpired) {
            return [
                'order'          => $this->hydrateOrderDto($order),
                'gateway_synced' => false,
            ];
        }

        $midtransOrderId = $this->resolveMidtransOrderId($order);

        try {
            $gatewayPayload = $this->midtransGateway->getTransactionStatus($midtransOrderId);
        } catch (MidtransGatewayException $e) {
            if ($e->getStatusCode() === 404) {
                $latest = $this->isExpired($order)
                    ? $this->expireUnpaidOrderAtomically($orderId)
                    : $this->hydrateOrderDto($order);

                return [
                    'order'          => $latest,
                    'gateway_synced' => false,
                ];
            }

            throw new ApiDomainException(
                'PAYMENT_GATEWAY_ERROR',
                $e->getMessage(),
                502,
            );
        }

        $updatedDto = $this->applyGatewayTransactionStatus($orderId, $gatewayPayload);

        return [
            'order'          => $updatedDto,
            'gateway_synced' => true,
        ];
    }

    /**
     * Menangani transisi status resmi Midtrans secara atomik & idempoten.
     * Dipakai bersama oleh Sync API (`E2-S5a`) dan Webhook Midtrans (`E2-S6`).
     *
     * @param array<string, mixed> $gatewayPayload
     *
     * @return array<string, mixed>
     */
    public function applyGatewayTransactionStatus(int $orderId, array $gatewayPayload): array
    {
        $txStatus   = strtolower(trim((string) ($gatewayPayload['transaction_status'] ?? '')));
        $fraud      = strtolower(trim((string) ($gatewayPayload['fraud_status'] ?? '')));
        $txId       = is_string($gatewayPayload['transaction_id'] ?? null) ? trim($gatewayPayload['transaction_id']) : null;
        $payType    = is_string($gatewayPayload['payment_type'] ?? null) ? trim($gatewayPayload['payment_type']) : null;
        $payloadOid = trim((string) ($gatewayPayload['order_id'] ?? ''));

        $nowSql = $this->utcNowSql();
        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $order = $this->lockOrderRow($orderId);
            if ($order === null) {
                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            $activeMidtransOrderId = $this->resolveMidtransOrderId($order);
            $isSuccessPayload      = in_array($txStatus, ['settlement', 'capture'], true)
                && ($fraud === '' || $fraud === 'accept');
            $isRefundPayload = in_array($txStatus, ['refund', 'partial_refund'], true);

            $currentStatus = (string) $order['status'];
            $currentPay    = (string) ($order['payment_status'] ?? 'unpaid');

            $isFinalPaidState = in_array($currentStatus, ['processing', 'shipped', 'ready_for_pickup', 'completed'], true)
                || $currentPay === 'paid';

            // Abaikan notifikasi non-sukses dari percobaan attempt lama yang sudah digantikan
            if ($payloadOid !== '' && $payloadOid !== $activeMidtransOrderId && ! $isSuccessPayload) {
                if ($isRefundPayload && $isFinalPaidState) {
                    log_message('warning', "Midtrans {$txStatus} untuk attempt lama {$payloadOid} diabaikan; transaksi aktif order #{$order['order_code']} memakai {$activeMidtransOrderId}.");
                }
                $this->db->transCommit();

                return $this->hydrateOrderDto($order);
            }

            // 1. Monotonic State Guard: Pesanan sudah dibayar/diproses
            if ($isFinalPaidState) {
                $paidEvent = null;
                if ($isSuccessPayload && $payloadOid !== '' && $payloadOid !== $activeMidtransOrderId) {
                    log_message('critical', "Double payment terdeteksi pada attempt {$payloadOid} sedangkan order #{$order['order_code']} sudah lunas pada {$activeMidtransOrderId}.");
                } elseif ($isRefundPayload) {
                    if (($order['refund_status'] ?? null) !== 'completed') {
                        $paidEvent = 'refund_completed';
                    }
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'refund_status'           => 'completed',
                        'midtrans_transaction_id' => $txId ?: ($order['midtrans_transaction_id'] ?? null),
                        'updated_at'              => $nowSql,
                    ]);
                    if ($txStatus === 'partial_refund') {
                        log_message('warning', "Midtrans partial_refund diterima untuk order #{$order['order_code']}.");
                    }
                    $order = $this->findOrderByIdOrFail($orderId);
                }

                if ($this->db->transStatus() === false) {
                    $this->db->transRollback();

                    throw new ApiDomainException('PAYMENT_SYNC_FAILED', 'Gagal memperbarui status refund pesanan.', 500);
                }
                $this->db->transCommit();

                if ($paidEvent !== null) {
                    $this->notificationService->dispatchOrderEvent($paidEvent, $order);
                }

                return $this->hydrateOrderDto($order);
            }

            // 2. Monotonic State Guard: Pesanan sudah dibatalkan
            if ($currentStatus === 'cancelled') {
                $cancelledEvent = null;
                if ($isSuccessPayload) {
                    // Late payment sesudah auto-cancel / pembatalan: tandai perlu refund tanpa overselling stok
                    if ($currentPay !== 'paid') {
                        $cancelledEvent = 'late_payment_refund_pending';
                    }
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'midtrans_order_id'       => $payloadOid !== '' ? $payloadOid : $activeMidtransOrderId,
                        'payment_status'          => 'paid',
                        'paid_at'                 => $order['paid_at'] ?? $nowSql,
                        'refund_status'           => $order['refund_status'] ?? 'pending',
                        'midtrans_transaction_id' => $txId ?: ($order['midtrans_transaction_id'] ?? null),
                        'payment_type'            => $payType ?: ($order['payment_type'] ?? null),
                        'updated_at'              => $nowSql,
                    ]);
                    log_message('critical', "Late payment terdeteksi pada cancelled order #{$order['order_code']}; ditandai refund_status=pending.");
                    $order = $this->findOrderByIdOrFail($orderId);
                } elseif ($isRefundPayload) {
                    if (($order['refund_status'] ?? null) !== 'completed') {
                        $cancelledEvent = 'refund_completed';
                    }
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'refund_status' => 'completed',
                        'updated_at'    => $nowSql,
                    ]);
                    $order = $this->findOrderByIdOrFail($orderId);
                }

                if ($this->db->transStatus() === false) {
                    $this->db->transRollback();

                    throw new ApiDomainException('PAYMENT_SYNC_FAILED', 'Gagal memperbarui status late payment pesanan.', 500);
                }
                $this->db->transCommit();

                if ($cancelledEvent !== null) {
                    $this->notificationService->dispatchOrderEvent($cancelledEvent, $order);
                }

                return $this->hydrateOrderDto($order);
            }

            // 3. Order masih pending_payment
            $pendingEvent = null;
            if ($currentStatus === 'pending_payment') {
                if ($isSuccessPayload) {
                    $pendingEvent = 'payment_paid';
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'midtrans_order_id'       => $payloadOid !== '' ? $payloadOid : $activeMidtransOrderId,
                        'status'                  => 'processing',
                        'payment_status'          => 'paid',
                        'paid_at'                 => $order['paid_at'] ?? $nowSql,
                        'midtrans_transaction_id' => $txId ?: ($order['midtrans_transaction_id'] ?? null),
                        'payment_type'            => $payType ?: ($order['payment_type'] ?? null),
                        'updated_at'              => $nowSql,
                    ]);
                } elseif ($txStatus === 'pending' || (in_array($txStatus, ['capture', 'settlement'], true) && $fraud === 'challenge')) {
                    $this->db->table('orders')->where('id', $orderId)->update([
                        'payment_status'          => 'unpaid',
                        'midtrans_transaction_id' => $txId ?: ($order['midtrans_transaction_id'] ?? null),
                        'payment_type'            => $payType ?: ($order['payment_type'] ?? null),
                        'updated_at'              => $nowSql,
                    ]);
                } elseif ($txStatus === 'deny' || ($fraud === 'deny' && in_array($txStatus, ['capture', 'settlement'], true))) {
                    if ($this->isExpired($order)) {
                        $pendingEvent = 'order_expired';
                        $this->expireLockedOrderRow($order, $nowSql);
                    } else {
                        if ($currentPay !== 'failed') {
                            $pendingEvent = 'payment_failed';
                        }
                        $this->db->table('orders')->where('id', $orderId)->update([
                            'status'                  => 'pending_payment',
                            'payment_status'          => 'failed',
                            'midtrans_transaction_id' => $txId ?: ($order['midtrans_transaction_id'] ?? null),
                            'payment_type'            => $payType ?: ($order['payment_type'] ?? null),
                            'updated_at'              => $nowSql,
                        ]);
                    }
                } elseif ($txStatus === 'expire') {
                    $pendingEvent = 'order_expired';
                    $this->cancelLockedOrderAndRestoreStock(
                        $order,
                        'expired',
                        'Melewati batas waktu pembayaran 1 jam.',
                        $nowSql,
                        $txId,
                        $payType,
                    );
                } elseif ($txStatus === 'cancel') {
                    $pendingEvent = 'order_cancelled';
                    $this->cancelLockedOrderAndRestoreStock(
                        $order,
                        'cancelled',
                        'Pembayaran dibatalkan melalui Midtrans.',
                        $nowSql,
                        $txId,
                        $payType,
                    );
                } else {
                    log_message('warning', "Status Midtrans tidak dikenal/diabaikan ({$txStatus}) untuk order #{$order['order_code']}.");
                }
            }

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();

                throw new ApiDomainException('PAYMENT_SYNC_FAILED', 'Gagal memperbarui status pembayaran pesanan.', 500);
            }

            $updated = $this->findOrderByIdOrFail($orderId);
            $this->db->transCommit();

            if ($pendingEvent !== null) {
                $this->notificationService->dispatchOrderEvent($pendingEvent, $updated);
            }

            return $this->hydrateOrderDto($updated);
        } catch (Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }
    }

    /**
     * Membatalkan pesanan pending_payment yang melewati expires_at dan memulihkan stok 1x secara atomik.
     *
     * @return array<string, mixed>
     */
    public function expireUnpaidOrderAtomically(int $orderId, ?DateTimeImmutable $nowUtc = null): array
    {
        return $this->expireUnpaidOrderWithOutcome($orderId, $nowUtc)['order'];
    }

    /**
     * Membatalkan pesanan kedaluwarsa sekaligus melaporkan apakah perubahan terjadi pada eksekusi ini (`expired_now`).
     *
     * @return array{order: array<string, mixed>, expired_now: bool}
     */
    public function expireUnpaidOrderWithOutcome(int $orderId, ?DateTimeImmutable $nowUtc = null): array
    {
        $resolvedNow = $this->resolveUtcNow($nowUtc);
        $nowSql      = $this->utcNowSql($resolvedNow);
        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $locked = $this->lockOrderRow($orderId);
            if ($locked === null) {
                throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            $expiredNow = false;
            if ($locked['status'] === 'pending_payment' && $this->isExpired($locked, $resolvedNow)) {
                $this->expireLockedOrderRow($locked, $nowSql);
                $expiredNow = true;
            }

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();

                throw new ApiDomainException('PAYMENT_EXPIRE_FAILED', 'Gagal memproses pembatalan kedaluwarsa pesanan.', 500);
            }

            $updated = $this->findOrderByIdOrFail($orderId);
            $this->db->transCommit();

            if ($expiredNow) {
                $this->notificationService->dispatchOrderEvent('order_expired', $updated);
            }

            return [
                'order'       => $this->hydrateOrderDto($updated),
                'expired_now' => $expiredNow,
            ];
        } catch (Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }
    }

    /**
     * @param array<string, mixed> $lockedOrder
     */
    private function expireLockedOrderRow(array $lockedOrder, string $nowSql): void
    {
        $this->cancelLockedOrderAndRestoreStock(
            $lockedOrder,
            'expired',
            'Melewati batas waktu pembayaran 1 jam.',
            $nowSql,
            null,
            null,
        );
    }

    /**
     * @param array<string, mixed> $lockedOrder
     */
    private function cancelLockedOrderAndRestoreStock(
        array $lockedOrder,
        string $targetPaymentStatus,
        string $reason,
        string $nowSql,
        ?string $txId,
        ?string $payType,
    ): void {
        $orderId = (int) $lockedOrder['id'];

        $updateData = [
            'status'                  => 'cancelled',
            'payment_status'          => $targetPaymentStatus,
            'cancelled_at'            => $lockedOrder['cancelled_at'] ?? $nowSql,
            'cancellation_reason'     => $lockedOrder['cancellation_reason'] ?? $reason,
            'midtrans_transaction_id' => $txId ?: ($lockedOrder['midtrans_transaction_id'] ?? null),
            'payment_type'            => $payType ?: ($lockedOrder['payment_type'] ?? null),
            'stock_restored_at'       => $this->restoreLockedOrderStock($lockedOrder, $nowSql),
            'updated_at'              => $nowSql,
        ];

        $this->db->table('orders')->where('id', $orderId)->update($updateData);
    }

    /**
     * Memulihkan stok produk dari order yang sedang terkunci (FOR UPDATE) secara idempoten (1x saja).
     * Mengembalikan timestamp final `stock_restored_at` agar caller aman menulis kolom tersebut.
     *
     * @param array<string, mixed> $lockedOrder
     */
    public function restoreLockedOrderStock(array $lockedOrder, string $nowSql): string
    {
        if (($lockedOrder['stock_restored_at'] ?? null) !== null) {
            return (string) $lockedOrder['stock_restored_at'];
        }

        $orderId      = (int) $lockedOrder['id'];
        $items        = $this->loadOrderItems($orderId);
        $qtyByProduct = [];
        foreach ($items as $item) {
            $pid                = (int) $item['product_id'];
            $qty                = (int) $item['quantity'];
            $qtyByProduct[$pid] = ($qtyByProduct[$pid] ?? 0) + $qty;
        }

        if ($qtyByProduct !== []) {
            ksort($qtyByProduct); // Anti-deadlock: kunci baris produk selalu urut ID ASC
            $pids         = array_keys($qtyByProduct);
            $placeholders = implode(',', array_fill(0, count($pids), '?'));
            $this->db->query(
                "SELECT id FROM products WHERE id IN ({$placeholders}) ORDER BY id ASC FOR UPDATE",
                $pids,
            )->getResultArray();

            foreach ($qtyByProduct as $pid => $restoreQty) {
                $this->db->query(
                    'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
                    [$restoreQty, $nowSql, $pid],
                );
            }
        }

        // Pulihkan kuota voucher 1x bersama stock_restored_at IS NULL (urutan lock: orders -> products -> vouchers)
        $voucherId = (int) ($lockedOrder['voucher_id'] ?? 0);
        if ($voucherId > 0) {
            $this->db->query(
                'UPDATE vouchers SET used_count = GREATEST(0, used_count - 1), updated_at = ? WHERE id = ?',
                [$nowSql, $voucherId],
            );
        }

        return $nowSql;
    }

    /**
     * @param array<string, mixed>       $order
     * @param list<array<string, mixed>> $items
     * @param array<string, mixed>       $user
     *
     * @return array<string, mixed>
     */
    private function buildSnapPayload(array $order, array $items, array $user, string $midtransOrderId): array
    {
        $totalAmount = (int) $order['total_amount'];
        if ($totalAmount <= 0) {
            throw new ApiDomainException('INVALID_ORDER_AMOUNT', 'Total tagihan pesanan tidak valid untuk pembayaran.', 422);
        }

        $itemDetails = [];
        $sumCheck    = 0;

        foreach ($items as $item) {
            $unitPrice = (int) $item['unit_price'];
            $qty       = (int) $item['quantity'];
            $sumCheck += $unitPrice * $qty;

            $itemDetails[] = [
                'id'       => 'PROD-' . (int) $item['product_id'],
                'price'    => $unitPrice,
                'quantity' => $qty,
                'name'     => $this->truncateSnapItemName((string) $item['product_name']),
            ];
        }

        $shippingCost = (int) ($order['shipping_cost'] ?? 0);
        if ($shippingCost > 0) {
            $courierLabel = trim((string) ($order['courier_code'] ?? '') . ' ' . (string) ($order['courier_service'] ?? ''));
            $shipName     = $courierLabel !== '' ? 'Ongkir (' . strtoupper($courierLabel) . ')' : 'Ongkos Kirim Ekspedisi';
            $sumCheck    += $shippingCost;
            $itemDetails[] = [
                'id'       => 'SHIPPING',
                'price'    => $shippingCost,
                'quantity' => 1,
                'name'     => $this->truncateSnapItemName($shipName),
            ];
        }

        $packagingFee = (int) ($order['protective_packaging_fee'] ?? 0);
        if ($packagingFee > 0) {
            $sumCheck    += $packagingFee;
            $itemDetails[] = [
                'id'       => 'PACKAGING',
                'price'    => $packagingFee,
                'quantity' => 1,
                'name'     => 'Biaya Kemasan Protektif Tanaman',
            ];
        }

        $discountAmount = (int) ($order['discount_amount'] ?? 0);
        if ($discountAmount > 0) {
            $sumCheck    -= $discountAmount;
            $itemDetails[] = [
                'id'       => 'DISCOUNT',
                'price'    => -$discountAmount,
                'quantity' => 1,
                'name'     => $this->truncateSnapItemName('Diskon Voucher ' . (string) ($order['voucher_code'] ?? '')),
            ];
        }

        if ($sumCheck !== $totalAmount) {
            throw new ApiDomainException(
                'ORDER_TOTAL_MISMATCH',
                'Ketidaksesuaian rincian item dengan total tagihan pesanan.',
                500,
            );
        }

        $shippingName = $this->sanitizeSnapText((string) ($order['shipping_recipient_name'] ?? ''));
        $userName     = $this->sanitizeSnapText((string) ($user['name'] ?? ''));
        $rawName      = $shippingName !== '' ? $shippingName : ($userName !== '' ? $userName : 'Pelanggan');

        $rawEmail = trim((string) ($user['email'] ?? ''));
        $email    = $rawEmail !== '' ? $rawEmail : 'customer@tunasmekarjaya.local';

        $customerDetails = [
            'first_name' => mb_strimwidth($rawName, 0, 100, ''),
            'email'      => $email,
        ];

        $shippingPhone = trim((string) ($order['shipping_recipient_phone'] ?? ''));
        $userPhone     = trim((string) ($user['phone'] ?? ''));
        $rawPhone      = $shippingPhone !== '' ? $shippingPhone : $userPhone;
        if ($rawPhone !== '') {
            $customerDetails['phone'] = mb_strimwidth($rawPhone, 0, 20, '');
        }

        $nowUtc     = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $expiresUtc = $this->parseUtc((string) $order['expires_at']);
        $remSeconds = $expiresUtc !== null ? ($expiresUtc->getTimestamp() - $nowUtc->getTimestamp()) : 3600;
        $duration   = max(1, min(self::MAX_EXPIRY_MINUTES, (int) ceil($remSeconds / 60)));

        return [
            'transaction_details' => [
                'order_id'     => $midtransOrderId,
                'gross_amount' => $totalAmount,
            ],
            'item_details'     => $itemDetails,
            'customer_details' => $customerDetails,
            'expiry'           => [
                'start_time' => $nowUtc->format('Y-m-d H:i:s O'),
                'unit'       => 'minute',
                'duration'   => $duration,
            ],
        ];
    }

    private function truncateSnapItemName(string $name): string
    {
        $clean = $this->sanitizeSnapText($name);
        if ($clean === '') {
            return 'Item Pesanan';
        }

        return mb_strimwidth($clean, 0, self::MAX_SNAP_ITEM_NAME_LENGTH, '...');
    }

    private function sanitizeSnapText(string $text): string
    {
        // Hapus karakter kontrol ASCII dan karakter 4-byte non-BMP (emoji) yang sering ditolak Snap API
        $stripped = preg_replace('/[\x00-\x1F\x7F]/u', ' ', $text) ?? $text;
        $stripped = preg_replace('/[\x{10000}-\x{10FFFF}]/u', '', $stripped) ?? $stripped;

        return trim(preg_replace('/\s+/u', ' ', $stripped) ?? $stripped);
    }

    /**
     * @return array<string, mixed>
     */
    private function findOwnedOrderOrFail(int $userId, int $orderId): array
    {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        $order = $this->db->table('orders')
            ->where('id', $orderId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if ($order === null) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        return $order;
    }

    /**
     * @return array<string, mixed>
     */
    private function findOrderByIdOrFail(int $orderId): array
    {
        $order = $this->db->table('orders')->where('id', $orderId)->get()->getRowArray();
        if ($order === null) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        return $order;
    }

    /**
     * @return array<string, mixed>|null
     */
    private function lockOrderRow(int $orderId): ?array
    {
        $row = $this->db->query('SELECT * FROM orders WHERE id = ? FOR UPDATE', [$orderId])->getRowArray();

        return is_array($row) ? $row : null;
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function loadOrderItems(int $orderId): array
    {
        return OrderQuerySupport::loadOrderItemsForOrder($this->db, $orderId);
    }

    /**
     * @param array<string, mixed> $order
     *
     * @return array<string, mixed>
     */
    private function hydrateOrderDto(array $order): array
    {
        $items = $this->loadOrderItems((int) $order['id']);

        return OrderDto::fromRows($order, $items);
    }

    /**
     * @param array<string, mixed> $order
     */
    private function resolveMidtransOrderId(array $order): string
    {
        $midtransId = $order['midtrans_order_id'] ?? null;
        if (is_string($midtransId) && trim($midtransId) !== '') {
            return trim($midtransId);
        }

        return (string) $order['order_code'];
    }

    /**
     * @param array<string, mixed> $order
     */
    private function isExpired(array $order, ?DateTimeImmutable $nowUtc = null): bool
    {
        $expiresAt = $this->parseUtc($order['expires_at'] ?? null);
        if ($expiresAt === null) {
            return false;
        }

        $resolvedNow = $this->resolveUtcNow($nowUtc);

        return $expiresAt->getTimestamp() <= $resolvedNow->getTimestamp();
    }

    private function parseUtc(mixed $value): ?DateTimeImmutable
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        try {
            return new DateTimeImmutable($value, new DateTimeZone('UTC'));
        } catch (Throwable) {
            return null;
        }
    }

    private function resolveUtcNow(?DateTimeImmutable $nowUtc = null): DateTimeImmutable
    {
        $utc = new DateTimeZone('UTC');

        return $nowUtc !== null
            ? $nowUtc->setTimezone($utc)
            : new DateTimeImmutable('now', $utc);
    }

    private function utcNowSql(?DateTimeImmutable $nowUtc = null): string
    {
        return $this->resolveUtcNow($nowUtc)->format('Y-m-d H:i:s');
    }
}
