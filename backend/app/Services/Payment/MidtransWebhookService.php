<?php

declare(strict_types=1);

namespace App\Services\Payment;

use App\Exceptions\ApiDomainException;
use App\Services\OrderPaymentService;
use CodeIgniter\Database\BaseConnection;
use Config\Services;

final class MidtransWebhookService
{
    private const PLACEHOLDER_SERVER_KEY = 'SB-Mid-server-REPLACE_ME';
    private const MAX_ORDER_ID_LENGTH    = 100;

    private string $serverKey;
    private OrderPaymentService $orderPaymentService;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?string $serverKey = null,
        ?OrderPaymentService $orderPaymentService = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn                      = $db ?? db_connect();
        $rawKey                    = $serverKey ?? (string) env('MIDTRANS_SERVER_KEY', '');
        $this->serverKey           = trim($rawKey);
        $this->orderPaymentService = $orderPaymentService ?? Services::orderPaymentService();
        $this->db                  = $conn;
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function handleNotification(array $payload): array
    {
        if ($this->serverKey === '' || $this->serverKey === self::PLACEHOLDER_SERVER_KEY) {
            throw new ApiDomainException(
                'WEBHOOK_UNCONFIGURED',
                'Layanan Webhook Midtrans belum terkonfigurasi.',
                503,
            );
        }

        // Validasi manual tanpa trim() pada order_id, status_code, & gross_amount agar SHA-512 persis
        $orderId    = $payload['order_id'] ?? null;
        $statusCode = $payload['status_code'] ?? null;
        $rawGross   = $payload['gross_amount'] ?? null;
        $signature  = $payload['signature_key'] ?? null;
        $txStatus   = $payload['transaction_status'] ?? null;

        if (
            ! is_string($orderId) || $orderId === '' || strlen($orderId) > self::MAX_ORDER_ID_LENGTH
            || ! is_string($statusCode) || $statusCode === ''
            || ! is_string($signature) || trim($signature) === ''
            || ! is_string($txStatus) || trim($txStatus) === ''
        ) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Payload webhook Midtrans tidak lengkap atau tidak valid.',
                422,
            );
        }

        $grossString = $this->extractRawGrossAmountString($rawGross);
        $cents       = $grossString !== null ? self::parseGrossAmountCents($grossString) : null;
        if ($grossString === null || $cents === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Format gross_amount pada webhook Midtrans tidak valid.',
                422,
                ['gross_amount' => 'Format gross_amount wajib desimal non-negatif valid.'],
            );
        }

        if (! self::verifySignature($orderId, $statusCode, $grossString, $this->serverKey, $signature)) {
            $safeOrderId    = self::sanitizeLogToken($orderId, 60);
            $safeStatusCode = self::sanitizeLogToken($statusCode, 16);
            log_message('warning', "Signature webhook Midtrans ditolak untuk order_id={$safeOrderId} status_code={$safeStatusCode}.");

            throw new ApiDomainException(
                'INVALID_WEBHOOK_SIGNATURE',
                'Signature notifikasi webhook Midtrans tidak valid.',
                401,
            );
        }

        $order = $this->findOrderByThreeStageLookup($orderId);
        if ($order === null) {
            $safeOrderId = self::sanitizeLogToken($orderId, 60);
            log_message('warning', "Order tidak ditemukan pada webhook Midtrans untuk order_id={$safeOrderId}.");

            throw new ApiDomainException(
                'ORDER_NOT_FOUND',
                'Pesanan terkait notifikasi pembayaran tidak ditemukan.',
                404,
            );
        }

        $expectedCents = ((int) $order['total_amount']) * 100;
        if ($cents !== $expectedCents) {
            log_message(
                'warning',
                "Nominal webhook Midtrans tidak cocok untuk order #{$order['order_code']} (payload_cents={$cents}, expected_cents={$expectedCents}).",
            );

            throw new ApiDomainException(
                'WEBHOOK_AMOUNT_MISMATCH',
                'Nominal gross_amount tidak sesuai dengan total tagihan pesanan.',
                422,
            );
        }

        $updated = $this->orderPaymentService->applyGatewayTransactionStatus((int) $order['id'], $payload);

        $safeOrderId  = self::sanitizeLogToken($orderId, 60);
        $safeTxStatus = self::sanitizeLogToken($txStatus, 32);
        log_message(
            'info',
            "Webhook Midtrans diproses: order_id={$safeOrderId} tx_status={$safeTxStatus} order_status={$updated['status']} payment_status={$updated['payment_status']}.",
        );

        return $updated;
    }

    public static function verifySignature(
        string $orderId,
        string $statusCode,
        string $rawGrossAmount,
        string $serverKey,
        string $signatureKey,
    ): bool {
        $normalizedSig = strtolower(trim($signatureKey));
        if (strlen($normalizedSig) !== 128 || ! ctype_xdigit($normalizedSig)) {
            return false;
        }

        $expected = hash('sha512', $orderId . $statusCode . $rawGrossAmount . $serverKey);

        return hash_equals($expected, $normalizedSig);
    }

    public static function parseGrossAmountCents(string $rawGrossAmount): ?int
    {
        if (preg_match('/^(\d+)(?:\.(\d{1,2}))?$/', $rawGrossAmount, $matches) !== 1) {
            return null;
        }

        // Proteksi integer overflow terhadap PHP_INT_MAX * 100 sebelum perkalian
        if (strlen($matches[1]) > 15) {
            return null;
        }

        $whole   = (int) $matches[1];
        $fracRaw = $matches[2] ?? '';
        $frac    = (int) str_pad($fracRaw, 2, '0', STR_PAD_RIGHT);

        return ($whole * 100) + $frac;
    }

    private static function sanitizeLogToken(string $value, int $maxLength): string
    {
        $clean = preg_replace('/[\r\n\t\x00-\x1F\x7F]+/', ' ', $value) ?? $value;

        return mb_strimwidth(trim($clean), 0, $maxLength, '...');
    }

    private function extractRawGrossAmountString(mixed $raw): ?string
    {
        if (is_string($raw)) {
            return $raw;
        }
        if (is_int($raw)) {
            return (string) $raw;
        }
        if (is_float($raw) && is_finite($raw) && $raw >= 0) {
            return sprintf('%.2f', $raw);
        }

        return null;
    }

    /**
     * Lookup 3-Tahap:
     * 1. Exact `midtrans_order_id`
     * 2. Exact `order_code`
     * 3. Attempt historis `{order_code}-R{n}` dengan `n <= payment_attempt`
     *
     * @return array<string, mixed>|null
     */
    private function findOrderByThreeStageLookup(string $midtransOrderId): ?array
    {
        $byMidtransId = $this->db->table('orders')
            ->where('midtrans_order_id', $midtransOrderId)
            ->get()
            ->getRowArray();
        if (is_array($byMidtransId)) {
            return $byMidtransId;
        }

        $byOrderCode = $this->db->table('orders')
            ->where('order_code', $midtransOrderId)
            ->get()
            ->getRowArray();
        if (is_array($byOrderCode)) {
            return $byOrderCode;
        }

        if (preg_match('/^(.+)-R([1-9]\d*)$/', $midtransOrderId, $matches) === 1) {
            $baseOrderCode = $matches[1];
            $attemptNumber = (int) $matches[2];
            $candidate     = $this->db->table('orders')
                ->where('order_code', $baseOrderCode)
                ->get()
                ->getRowArray();

            if (is_array($candidate) && $attemptNumber <= (int) ($candidate['payment_attempt'] ?? 0)) {
                return $candidate;
            }
        }

        return null;
    }
}
