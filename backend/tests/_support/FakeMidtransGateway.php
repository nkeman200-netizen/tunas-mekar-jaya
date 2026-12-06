<?php

declare(strict_types=1);

namespace Tests\Support;

use App\Services\Payment\MidtransGatewayException;
use App\Services\Payment\MidtransGatewayInterface;

final class FakeMidtransGateway implements MidtransGatewayInterface
{
    public bool $shouldFailSnap = false;

    public string $snapFailureMessage = 'Layanan pembayaran Midtrans Snap sedang tidak tersedia.';

    public int $snapFailureStatusCode = 503;

    /** @var list<array<string, mixed>> */
    public array $snapCalls = [];

    /** @var list<string> */
    public array $statusCalls = [];

    /** @var array<string, array<string, mixed>> */
    public array $statusResponsesByOrderId = [];

    public int $statusDefaultHttpCode = 200;

    private int $tokenSequence = 0;

    public function createSnapTransaction(array $payload): array
    {
        $this->snapCalls[] = $payload;

        if ($this->shouldFailSnap) {
            throw new MidtransGatewayException($this->snapFailureMessage, $this->snapFailureStatusCode);
        }

        $this->tokenSequence++;
        $orderId = (string) ($payload['transaction_details']['order_id'] ?? ('ORD-' . $this->tokenSequence));

        return [
            'token'        => 'snap-token-' . $orderId . '-seq' . $this->tokenSequence,
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-' . $orderId . '-seq' . $this->tokenSequence,
        ];
    }

    public function getTransactionStatus(string $midtransOrderId): array
    {
        $this->statusCalls[] = $midtransOrderId;

        if (isset($this->statusResponsesByOrderId[$midtransOrderId])) {
            $configured = $this->statusResponsesByOrderId[$midtransOrderId];
            if (($configured['http_status'] ?? 200) >= 400) {
                throw new MidtransGatewayException(
                    (string) ($configured['message'] ?? 'Transaksi belum ditemukan di Midtrans.'),
                    (int) $configured['http_status'],
                );
            }

            return $configured;
        }

        if ($this->statusDefaultHttpCode >= 400) {
            throw new MidtransGatewayException('Transaksi belum ditemukan di Midtrans.', $this->statusDefaultHttpCode);
        }

        return [
            'order_id'           => $midtransOrderId,
            'transaction_id'     => 'mid-tx-' . $midtransOrderId,
            'transaction_status' => 'pending',
            'payment_type'       => 'bank_transfer',
            'status_code'        => '201',
        ];
    }
}
