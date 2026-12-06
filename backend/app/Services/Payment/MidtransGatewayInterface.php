<?php

declare(strict_types=1);

namespace App\Services\Payment;

interface MidtransGatewayInterface
{
    /**
     * Membuat transaksi Snap di Midtrans dan mengembalikan token serta redirect URL.
     *
     * @param array<string, mixed> $payload
     *
     * @return array{token: string, redirect_url: string}
     *
     * @throws MidtransGatewayException
     */
    public function createSnapTransaction(array $payload): array;

    /**
     * Mengambil status resmi transaksi dari Midtrans Core API.
     *
     * @return array<string, mixed>
     *
     * @throws MidtransGatewayException
     */
    public function getTransactionStatus(string $midtransOrderId): array;
}
