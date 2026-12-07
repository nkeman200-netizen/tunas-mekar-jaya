<?php

declare(strict_types=1);

namespace App\Services\Notification;

use App\DTO\NotificationDto;
use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class NotificationService
{
    public const MAX_ACTIVE_TOKENS_PER_USER = 10;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;
    private FcmGatewayInterface $fcmGateway;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?FcmGatewayInterface $fcmGateway = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn             = $db ?? db_connect();
        $this->db         = $conn;
        $this->fcmGateway = $fcmGateway ?? Services::fcmGateway();
    }

    /**
     * Registrasi atau ambil-alih kepemilikan device token secara atomik (maks. 10 token aktif/user).
     *
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function upsertDeviceToken(int $userId, array $payload): array
    {
        $token      = $this->validateTokenOrFail($payload['token'] ?? null);
        $platform   = $this->validatePlatformOrFail($payload['platform'] ?? 'android');
        $deviceName = $this->validateDeviceNameOrFail($payload['device_name'] ?? null);

        $tokenHash = hash('sha256', $token);
        $nowSql    = $this->utcNowSql();

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            // Lock hierarki induk `users` sebelum mutasi `fcm_tokens` (mencegah gap-lock deadlock paralel)
            $lockedUser = $this->db->query(
                'SELECT id FROM users WHERE id = ? FOR UPDATE',
                [$userId],
            )->getRowArray();

            if (! is_array($lockedUser)) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('UNAUTHORIZED', 'Akun pengguna tidak ditemukan.', 401);
            }

            $sql = 'INSERT INTO fcm_tokens (user_id, token_hash, token, platform, device_name, is_active, last_seen_at, created_at, updated_at) '
                . 'VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?) '
                . 'ON DUPLICATE KEY UPDATE '
                . 'user_id = VALUES(user_id), '
                . 'token = VALUES(token), '
                . 'platform = VALUES(platform), '
                . 'device_name = VALUES(device_name), '
                . 'is_active = 1, '
                . 'last_seen_at = VALUES(last_seen_at), '
                . 'updated_at = VALUES(updated_at)';

            $this->db->query($sql, [
                $userId,
                $tokenHash,
                $token,
                $platform,
                $deviceName,
                $nowSql,
                $nowSql,
                $nowSql,
            ]);

            // Kunci baris aktif milik user dan nonaktifkan token terlama jika melebihi batas 10 (Anti-DoS fan-out)
            $activeRows = $this->db->query(
                'SELECT id FROM fcm_tokens WHERE user_id = ? AND is_active = 1 ORDER BY last_seen_at DESC, id DESC FOR UPDATE',
                [$userId],
            )->getResultArray();

            if (count($activeRows) > self::MAX_ACTIVE_TOKENS_PER_USER) {
                $idsToDisable = [];
                foreach (array_slice($activeRows, self::MAX_ACTIVE_TOKENS_PER_USER) as $excess) {
                    $idsToDisable[] = (int) $excess['id'];
                }

                if ($idsToDisable !== []) {
                    $this->db->table('fcm_tokens')
                        ->whereIn('id', $idsToDisable)
                        ->update(['is_active' => 0, 'updated_at' => $nowSql]);
                }
            }

            if ($this->db->transStatus() === false) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('DEVICE_TOKEN_SAVE_FAILED', 'Gagal menyimpan token perangkat.', 500);
            }

            $txActive = false;
            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->db->transRollback();
            }

            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            log_message('error', 'NotificationService::upsertDeviceToken failed: ' . $e->getMessage());

            throw new ApiDomainException('DEVICE_TOKEN_SAVE_FAILED', 'Gagal menyimpan token perangkat.', 500);
        }

        $row = $this->db->table('fcm_tokens')
            ->select('id, platform, device_name, is_active, last_seen_at')
            ->where('token_hash', $tokenHash)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException('DEVICE_TOKEN_SAVE_FAILED', 'Gagal memuat ulang data token perangkat.', 500);
        }

        return [
            'id'           => (int) $row['id'],
            'platform'     => (string) $row['platform'],
            'device_name'  => $row['device_name'] !== null ? (string) $row['device_name'] : null,
            'is_active'    => (bool) ((int) $row['is_active']),
            'last_seen_at' => $this->toIso8601($row['last_seen_at'] ?? null),
        ];
    }

    /**
     * Menonaktifkan token perangkat milik user aktif saja (anti-IDOR).
     *
     * @param array<string, mixed> $payload
     *
     * @return array{deactivated: bool}
     */
    public function deactivateDeviceToken(int $userId, array $payload): array
    {
        $token     = $this->validateTokenOrFail($payload['token'] ?? null);
        $tokenHash = hash('sha256', $token);
        $nowSql    = $this->utcNowSql();

        $this->db->table('fcm_tokens')
            ->where('token_hash', $tokenHash)
            ->where('user_id', $userId)
            ->where('is_active', 1)
            ->update([
                'is_active'  => 0,
                'updated_at' => $nowSql,
            ]);

        return ['deactivated' => $this->db->affectedRows() > 0];
    }

    /**
     * Menonaktifkan seluruh device token milik user (saat penonaktifan staff, ganti/reset sandi, atau reuse token).
     */
    public function revokeAllUserTokens(int $userId): void
    {
        if ($userId <= 0) {
            return;
        }

        try {
            $nowSql = $this->utcNowSql();
            $this->db->table('fcm_tokens')
                ->where('user_id', $userId)
                ->where('is_active', 1)
                ->update([
                    'is_active'  => 0,
                    'updated_at' => $nowSql,
                ]);
        } catch (Throwable $e) {
            log_message('error', "NotificationService::revokeAllUserTokens failed userId={$userId}: {$e->getMessage()}");
        }
    }

    /**
     * @param array<string, mixed> $query
     *
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listUserNotifications(int $userId, array $query = []): array
    {
        $page    = is_numeric($query['page'] ?? null) ? max(1, min(100000, (int) $query['page'])) : 1;
        $perPage = is_numeric($query['per_page'] ?? null) ? max(1, min(50, (int) $query['per_page'])) : 20;

        $unreadRaw  = strtolower(trim((string) ($query['unread_only'] ?? '0')));
        $unreadOnly = in_array($unreadRaw, ['1', 'true', 'yes'], true);

        $countBuilder = $this->db->table('notifications')->where('user_id', $userId);
        if ($unreadOnly) {
            $countBuilder->where('is_read', 0);
        }
        $total = (int) $countBuilder->countAllResults();

        $offset = ($page - 1) * $perPage;
        $listBuilder = $this->db->table('notifications')->where('user_id', $userId);
        if ($unreadOnly) {
            $listBuilder->where('is_read', 0);
        }
        $rows = $listBuilder
            ->orderBy('id', 'DESC')
            ->limit($perPage, $offset)
            ->get()
            ->getResultArray();

        $items = [];
        foreach ($rows as $row) {
            $items[] = NotificationDto::fromRow($row);
        }

        return [
            'items'    => $items,
            'page'     => $page,
            'per_page' => $perPage,
            'total'    => $total,
        ];
    }

    public function countUnread(int $userId): int
    {
        return (int) $this->db->table('notifications')
            ->where('user_id', $userId)
            ->where('is_read', 0)
            ->countAllResults();
    }

    /**
     * @return array{notification: array<string, mixed>, unread_count: int}
     */
    public function markAsRead(int $userId, int $notificationId): array
    {
        if ($notificationId <= 0) {
            throw new ApiDomainException('NOTIFICATION_NOT_FOUND', 'Notifikasi tidak ditemukan.', 404);
        }

        $row = $this->db->table('notifications')
            ->where('id', $notificationId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException('NOTIFICATION_NOT_FOUND', 'Notifikasi tidak ditemukan.', 404);
        }

        if ((int) $row['is_read'] === 0) {
            $nowSql = $this->utcNowSql();
            $this->db->table('notifications')
                ->where('id', $notificationId)
                ->where('user_id', $userId)
                ->where('is_read', 0)
                ->update([
                    'is_read'    => 1,
                    'read_at'    => $nowSql,
                    'updated_at' => $nowSql,
                ]);

            $row = $this->db->table('notifications')
                ->where('id', $notificationId)
                ->where('user_id', $userId)
                ->get()
                ->getRowArray() ?? $row;
        }

        return [
            'notification' => NotificationDto::fromRow($row),
            'unread_count' => $this->countUnread($userId),
        ];
    }

    /**
     * @return array{updated_count: int, unread_count: int}
     */
    public function markAllAsRead(int $userId): array
    {
        $nowSql = $this->utcNowSql();
        $this->db->table('notifications')
            ->where('user_id', $userId)
            ->where('is_read', 0)
            ->update([
                'is_read'    => 1,
                'read_at'    => $nowSql,
                'updated_at' => $nowSql,
            ]);

        return [
            'updated_count' => max(0, $this->db->affectedRows()),
            'unread_count'  => 0,
        ];
    }

    /**
     * Non-blocking post-commit dispatch notifikasi untuk 1 transaksi order.
     *
     * @param array<string, mixed> $orderRow
     */
    public function dispatchOrderEvent(string $eventType, array $orderRow): void
    {
        try {
            $orderId   = (int) ($orderRow['id'] ?? 0);
            $userId    = (int) ($orderRow['user_id'] ?? 0);
            $orderCode = trim((string) ($orderRow['order_code'] ?? ('#' . $orderId)));

            if ($orderId <= 0 || $userId <= 0) {
                return;
            }

            if ($eventType === 'cancellation_requested') {
                $this->dispatchCancellationRequestToOwners($orderRow);

                return;
            }

            $spec = $this->buildCustomerEventSpec($eventType, $orderRow, $orderCode);
            if ($spec === null) {
                return;
            }

            $this->insertInboxAndPush(
                $userId,
                $orderId,
                $spec['event_key'],
                $eventType,
                $spec['title'],
                $spec['body'],
                $spec['data'],
            );
        } catch (Throwable $e) {
            log_message('error', "NotificationService::dispatchOrderEvent({$eventType}) non-blocking error: {$e->getMessage()}");
        }
    }

    /**
     * @param array<string, mixed> $orderRow
     */
    private function dispatchCancellationRequestToOwners(array $orderRow): void
    {
        $orderId     = (int) $orderRow['id'];
        $orderCode   = trim((string) ($orderRow['order_code'] ?? ('#' . $orderId)));
        $requestedTs = $this->compactUtcStamp($orderRow['cancellation_requested_at'] ?? null);
        $eventKey    = "order:{$orderId}:cancel_req:{$requestedTs}";
        $reason      = trim((string) ($orderRow['cancellation_reason'] ?? ''));

        $owners = $this->db->table('users')
            ->select('id')
            ->where('role', 'owner')
            ->where('is_active', 1)
            ->get()
            ->getResultArray();

        $title = "Pengajuan Batal Pesanan {$orderCode}";
        $body  = $reason !== ''
            ? "Pelanggan mengajukan pembatalan untuk pesanan {$orderCode}. Alasan: {$reason}"
            : "Pelanggan mengajukan pembatalan untuk pesanan {$orderCode}. Silakan tinjau.";

        $data = [
            'order_id'   => (string) $orderId,
            'order_code' => $orderCode,
            'status'     => (string) ($orderRow['status'] ?? 'cancel_requested'),
            'deep_link'  => '/admin/owner/cancellations',
        ];

        foreach ($owners as $owner) {
            $ownerId = (int) ($owner['id'] ?? 0);
            if ($ownerId <= 0) {
                continue;
            }

            $systemicAborted = $this->insertInboxAndPush(
                $ownerId,
                $orderId,
                $eventKey,
                'cancellation_requested',
                $title,
                $body,
                $data,
            );
            // Tetap sisipkan Inbox owner lain meski push di-skip jika global outage?
            // Ya: kirim dengan push enabled hanya jika belum systemicAborted.
            if ($systemicAborted) {
                foreach ($owners as $remOwner) {
                    $remId = (int) ($remOwner['id'] ?? 0);
                    if ($remId <= $ownerId || $remId <= 0) {
                        continue;
                    }
                    $this->insertInboxAndPush(
                        $remId,
                        $orderId,
                        $eventKey,
                        'cancellation_requested',
                        $title,
                        $body,
                        $data,
                        false,
                    );
                }
                break;
            }
        }
    }

    /**
     * @param array<string, mixed> $orderRow
     *
     * @return array{event_key: string, title: string, body: string, data: array<string, string>}|null
     */
    private function buildCustomerEventSpec(string $eventType, array $orderRow, string $orderCode): ?array
    {
        $orderId = (int) $orderRow['id'];
        $deep    = "/orders/{$orderId}";
        $status  = (string) ($orderRow['status'] ?? '');

        $baseData = [
            'order_id'   => (string) $orderId,
            'order_code' => $orderCode,
            'status'     => $status,
            'deep_link'  => $deep,
        ];

        switch ($eventType) {
            case 'payment_paid':
                return [
                    'event_key' => "order:{$orderId}:payment_paid",
                    'title'     => "Pembayaran Diterima ({$orderCode})",
                    'body'      => "Pembayaran untuk pesanan {$orderCode} telah dikonfirmasi. Pesanan sedang diproses toko.",
                    'data'      => $baseData,
                ];

            case 'payment_failed':
                $attempt = max(1, (int) ($orderRow['payment_attempt'] ?? 1));

                return [
                    'event_key' => "order:{$orderId}:payment_failed:{$attempt}",
                    'title'     => "Pembayaran Gagal ({$orderCode})",
                    'body'      => "Pembayaran untuk pesanan {$orderCode} ditolak. Silakan pilih metode pembayaran lain sebelum kedaluwarsa.",
                    'data'      => $baseData,
                ];

            case 'late_payment_refund_pending':
                return [
                    'event_key' => "order:{$orderId}:late_payment_refund_pending",
                    'title'     => "Pembayaran Terlambat Terdeteksi ({$orderCode})",
                    'body'      => "Pembayaran diterima setelah pesanan {$orderCode} dibatalkan dan kini berstatus Menunggu Refund.",
                    'data'      => $baseData,
                ];

            case 'order_expired':
                return [
                    'event_key' => "order:{$orderId}:order_expired",
                    'title'     => "Pesanan Kedaluwarsa ({$orderCode})",
                    'body'      => "Pesanan {$orderCode} otomatis dibatalkan karena melewati batas waktu pembayaran 1 jam.",
                    'data'      => $baseData,
                ];

            case 'order_cancelled':
                return [
                    'event_key' => "order:{$orderId}:order_cancelled",
                    'title'     => "Pesanan Dibatalkan ({$orderCode})",
                    'body'      => "Pesanan {$orderCode} telah dibatalkan dan stok produk dilepaskan kembali.",
                    'data'      => $baseData,
                ];

            case 'order_shipped':
                $resi = trim((string) ($orderRow['tracking_number'] ?? ''));
                $body = $resi !== ''
                    ? "Pesanan {$orderCode} sedang dikirim dengan nomor resi {$resi}."
                    : "Pesanan {$orderCode} telah diserahkan ke kurir ekspedisi.";

                return [
                    'event_key' => "order:{$orderId}:order_shipped",
                    'title'     => "Pesanan Dikirim ({$orderCode})",
                    'body'      => $body,
                    'data'      => $baseData + ($resi !== '' ? ['tracking_number' => $resi] : []),
                ];

            case 'order_ready_for_pickup':
                return [
                    'event_key' => "order:{$orderId}:order_ready_for_pickup",
                    'title'     => "Pesanan Siap Diambil ({$orderCode})",
                    'body'      => "Pesanan {$orderCode} sudah siap diambil langsung di gerai Tunas Mekar Jaya.",
                    'data'      => $baseData,
                ];

            case 'order_completed':
                return [
                    'event_key' => "order:{$orderId}:order_completed",
                    'title'     => "Pesanan Selesai ({$orderCode})",
                    'body'      => "Pesanan {$orderCode} telah selesai. Terima kasih telah berbelanja di Tunas Mekar Jaya.",
                    'data'      => $baseData,
                ];

            case 'cancellation_approved':
                return [
                    'event_key' => "order:{$orderId}:cancel_approved",
                    'title'     => "Pembatalan Disetujui ({$orderCode})",
                    'body'      => "Pengajuan pembatalan pesanan {$orderCode} disetujui Owner. Status refund: Menunggu Refund.",
                    'data'      => $baseData,
                ];

            case 'cancellation_rejected':
                $revTs = $this->compactUtcStamp($orderRow['cancellation_reviewed_at'] ?? null);

                return [
                    'event_key' => "order:{$orderId}:cancel_rejected:{$revTs}",
                    'title'     => "Pengajuan Batal Ditolak ({$orderCode})",
                    'body'      => "Pengajuan pembatalan pesanan {$orderCode} tidak disetujui; pesanan tetap diproses toko.",
                    'data'      => $baseData,
                ];

            case 'refund_completed':
                return [
                    'event_key' => "order:{$orderId}:refund_completed",
                    'title'     => "Refund Selesai ({$orderCode})",
                    'body'      => "Pengembalian dana untuk pesanan {$orderCode} telah ditandai selesai oleh Owner.",
                    'data'      => $baseData,
                ];

            default:
                return null;
        }
    }

    /**
     * Menyisipkan Inbox dengan INSERT IGNORE; hanya mengirim push FCM apabila baris baru benar-benar tersisip.
     * Mengembalikan `true` jika push dihentikan lebih awal akibat gangguan FCM/OAuth sistemik (bukan token error).
     *
     * @param array<string, string> $data
     */
    private function insertInboxAndPush(
        int $userId,
        int $orderId,
        string $eventKey,
        string $type,
        string $title,
        string $body,
        array $data,
        bool $attemptPush = true,
    ): bool {
        $safeTitle    = $this->truncateUtf8($title, 150);
        $safeBody     = $this->truncateUtf8($body, 500);
        $safeEventKey = $this->truncateUtf8($eventKey, 120);
        $dataJson     = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $nowSql       = $this->utcNowSql();

        $this->db->query(
            'INSERT IGNORE INTO notifications (user_id, order_id, event_key, type, title, body, data_json, is_read, read_at, created_at, updated_at) '
            . 'VALUES (?, ?, ?, ?, ?, ?, ?, 0, NULL, ?, ?)',
            [
                $userId,
                $orderId,
                $safeEventKey,
                $type,
                $safeTitle,
                $safeBody,
                is_string($dataJson) ? $dataJson : null,
                $nowSql,
                $nowSql,
            ],
        );

        // Strict idempotency: jika baris sudah pernah ada (affectedRows === 0), hentikan push FCM
        if ($this->db->affectedRows() !== 1) {
            $dbError = $this->db->error();
            if (($dbError['code'] ?? 0) !== 0) {
                log_message('warning', 'Insert notification skipped with DB warning code=' . (string) $dbError['code']);
            }

            return false;
        }

        if (! $attemptPush) {
            return true;
        }

        $notifId = (int) $this->db->insertID();
        $tokens  = $this->db->table('fcm_tokens')
            ->select('id, token')
            ->where('user_id', $userId)
            ->where('is_active', 1)
            ->orderBy('last_seen_at', 'DESC')
            ->limit(self::MAX_ACTIVE_TOKENS_PER_USER)
            ->get()
            ->getResultArray();

        $pushData = $data + [
            'notification_id' => (string) $notifId,
            'type'            => $type,
        ];

        foreach ($tokens as $tokenRow) {
            $tokenId = (int) $tokenRow['id'];
            $token   = (string) $tokenRow['token'];

            try {
                $this->fcmGateway->sendToToken($token, $safeTitle, $safeBody, $pushData);
            } catch (FcmGatewayException $e) {
                if ($e->isPermanentTokenError()) {
                    $this->db->table('fcm_tokens')
                        ->where('id', $tokenId)
                        ->update(['is_active' => 0, 'updated_at' => $this->utcNowSql()]);
                    log_message('warning', "FCM push deactivated invalid tokenId={$tokenId} notifId={$notifId}.");
                    continue;
                }

                log_message('warning', "FCM push warning notifId={$notifId} tokenId={$tokenId}: {$e->getMessage()}");

                if ($this->isSystemicGatewayFailure($e)) {
                    return true;
                }
            } catch (Throwable $e) {
                log_message('warning', "FCM push failure notifId={$notifId} tokenId={$tokenId}: {$e->getMessage()}");

                return true;
            }
        }

        return false;
    }

    private function isSystemicGatewayFailure(FcmGatewayException $e): bool
    {
        if ($e->getStatusCode() >= 500 || in_array($e->getStatusCode(), [401, 403], true)) {
            return true;
        }

        return in_array(
            $e->getFcmErrorCode(),
            ['MISCONFIGURED', 'OAUTH_SIGN_FAILED', 'OAUTH_FAILED', 'OAUTH_NETWORK_ERROR', 'FCM_NETWORK_ERROR', 'UNAVAILABLE'],
            true,
        );
    }

    private function validateTokenOrFail(mixed $raw): string
    {
        if (! is_string($raw)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['token' => 'Token perangkat wajib berupa string.'],
            );
        }

        $trimmed = trim($raw);
        if (preg_match('/^\S{32,512}$/', $trimmed) !== 1 || preg_match('/[\x00-\x1F\x7F]/', $trimmed) === 1) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['token' => 'Token perangkat harus terdiri dari 32 hingga 512 karakter tanpa spasi.'],
            );
        }

        return $trimmed;
    }

    private function validatePlatformOrFail(mixed $raw): string
    {
        if ($raw === null || $raw === '') {
            return 'android';
        }

        if (! is_string($raw)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['platform' => 'Platform tidak valid.'],
            );
        }

        $normalized = strtolower(trim($raw));
        if (! in_array($normalized, ['android', 'ios', 'web', 'other'], true)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['platform' => 'Platform harus android, ios, web, atau other.'],
            );
        }

        return $normalized;
    }

    private function validateDeviceNameOrFail(mixed $raw): ?string
    {
        if ($raw === null) {
            return null;
        }

        if (! is_string($raw)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['device_name' => 'Nama perangkat harus berupa teks.'],
            );
        }

        $clean = trim((string) preg_replace('/[\x00-\x1F\x7F]/u', ' ', $raw));
        if ($clean === '') {
            return null;
        }

        if (mb_strlen($clean, 'UTF-8') > 100) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid.',
                422,
                ['device_name' => 'Nama perangkat maksimal 100 karakter.'],
            );
        }

        return $clean;
    }

    private function truncateUtf8(string $text, int $maxChars): string
    {
        $clean = trim((string) preg_replace('/\s+/u', ' ', (string) preg_replace('/[\x00-\x1F\x7F]/u', ' ', $text)));
        if (mb_strlen($clean, 'UTF-8') <= $maxChars) {
            return $clean;
        }

        return mb_substr($clean, 0, $maxChars - 3, 'UTF-8') . '...';
    }

    private function compactUtcStamp(mixed $sqlDate): string
    {
        if (is_string($sqlDate) && trim($sqlDate) !== '') {
            $trimmed = trim($sqlDate);
            $hasTz   = str_contains($trimmed, 'T') || str_ends_with($trimmed, 'Z') || preg_match('/[+-]\d{2}:\d{2}$/', $trimmed) === 1;
            $ts      = strtotime($hasTz ? $trimmed : ($trimmed . ' UTC'));
            if ($ts !== false) {
                return gmdate('YmdHis', $ts);
            }
        }

        return gmdate('YmdHis');
    }

    private function utcNowSql(): string
    {
        return (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');
    }

    private function toIso8601(mixed $value): ?string
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        $dt = DateTimeImmutable::createFromFormat('Y-m-d H:i:s', trim($value), new DateTimeZone('UTC'));

        return $dt !== false ? $dt->format(DateTimeImmutable::ATOM) : null;
    }
}
