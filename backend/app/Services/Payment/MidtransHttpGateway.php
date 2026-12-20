<?php

declare(strict_types=1);

namespace App\Services\Payment;

use CodeIgniter\HTTP\CURLRequest;
use Config\Services;
use Throwable;

final class MidtransHttpGateway implements MidtransGatewayInterface
{
    private const PLACEHOLDER_SERVER_KEY = 'SB-Mid-server-REPLACE_ME';
    private const SANDBOX_SNAP_BASE_URL  = 'https://app.sandbox.midtrans.com';
    private const PROD_SNAP_BASE_URL     = 'https://app.midtrans.com';
    private const SANDBOX_CORE_BASE_URL  = 'https://api.sandbox.midtrans.com';
    private const PROD_CORE_BASE_URL     = 'https://api.midtrans.com';

    private string $serverKey;
    private string $snapBaseUrl;
    private string $coreBaseUrl;
    private ?CURLRequest $httpClient;

    public function __construct(
        ?string $serverKey = null,
        ?bool $isProduction = null,
        ?string $snapBaseUrl = null,
        ?string $coreBaseUrl = null,
        ?CURLRequest $httpClient = null,
    ) {
        $rawKey          = $serverKey ?? (string) env('MIDTRANS_SERVER_KEY', '');
        $this->serverKey = trim($rawKey);

        $envProd = env('MIDTRANS_IS_PRODUCTION', false);
        $prod    = $isProduction ?? (is_bool($envProd)
            ? $envProd
            : in_array(strtolower(trim((string) $envProd)), ['1', 'true', 'yes'], true));

        $rawSnap = $snapBaseUrl ?? (string) env('MIDTRANS_SNAP_URL', '');
        $rawCore = $coreBaseUrl ?? (string) env('MIDTRANS_CORE_URL', '');

        $defaultSnap = $prod ? self::PROD_SNAP_BASE_URL : self::SANDBOX_SNAP_BASE_URL;
        $defaultCore = $prod ? self::PROD_CORE_BASE_URL : self::SANDBOX_CORE_BASE_URL;

        $this->snapBaseUrl = rtrim(trim($rawSnap) !== '' ? trim($rawSnap) : $defaultSnap, '/');
        $this->coreBaseUrl = rtrim(trim($rawCore) !== '' ? trim($rawCore) : $defaultCore, '/');
        $this->httpClient  = $httpClient;
    }

    public function createSnapTransaction(array $payload): array
    {
        $this->assertConfigured();
        $client = $this->resolveClient();

        try {
            $response = $client->post($this->snapBaseUrl . '/snap/v1/transactions', [
                'headers' => [
                    'Authorization' => 'Basic ' . base64_encode($this->serverKey . ':'),
                    'Accept'        => 'application/json',
                    'Content-Type'  => 'application/json',
                ],
                'json' => $payload,
            ]);
        } catch (Throwable $e) {
            throw new MidtransGatewayException('Gagal menghubungi layanan pembayaran Midtrans Snap.', 503, $e);
        }

        $statusCode = $response->getStatusCode();
        $decoded    = json_decode((string) $response->getBody(), true);

        if ($statusCode < 200 || $statusCode >= 300) {
            $detail = $this->extractGatewayErrorMessage($decoded, "Midtrans Snap mengembalikan HTTP {$statusCode}.");

            throw new MidtransGatewayException($detail, $statusCode);
        }

        if (
            ! is_array($decoded)
            || ! is_string($decoded['token'] ?? null)
            || trim($decoded['token']) === ''
            || ! is_string($decoded['redirect_url'] ?? null)
            || trim($decoded['redirect_url']) === ''
        ) {
            throw new MidtransGatewayException('Format respons token Midtrans Snap tidak valid.', 502);
        }

        return [
            'token'        => trim($decoded['token']),
            'redirect_url' => trim($decoded['redirect_url']),
        ];
    }

    public function getTransactionStatus(string $midtransOrderId): array
    {
        $this->assertConfigured();
        $cleanOrderId = trim($midtransOrderId);
        if ($cleanOrderId === '') {
            throw new MidtransGatewayException('Order ID Midtrans tidak valid.', 400);
        }

        $client = $this->resolveClient();

        try {
            $response = $client->get($this->coreBaseUrl . '/v2/' . rawurlencode($cleanOrderId) . '/status', [
                'headers' => [
                    'Authorization' => 'Basic ' . base64_encode($this->serverKey . ':'),
                    'Accept'        => 'application/json',
                ],
            ]);
        } catch (Throwable $e) {
            throw new MidtransGatewayException('Gagal menghubungi Midtrans Core API untuk sinkronisasi status.', 503, $e);
        }

        $statusCode = $response->getStatusCode();
        $decoded    = json_decode((string) $response->getBody(), true);

        if ($statusCode < 200 || $statusCode >= 300) {
            $detail = $this->extractGatewayErrorMessage($decoded, "Midtrans Core API mengembalikan HTTP {$statusCode}.");

            throw new MidtransGatewayException($detail, $statusCode);
        }

        if (! is_array($decoded)) {
            throw new MidtransGatewayException('Format respons status transaksi Midtrans tidak valid.', 502);
        }

        return $decoded;
    }

    private function assertConfigured(): void
    {
        if ($this->serverKey === '' || $this->serverKey === self::PLACEHOLDER_SERVER_KEY) {
            throw new MidtransGatewayException('Konfigurasi kredensial server key Midtrans belum diatur.', 503);
        }
    }

    private function resolveClient(): CURLRequest
    {
        return $this->httpClient ?? Services::curlrequest([
            'http_errors'     => false,
            'timeout'         => 15,
            'connect_timeout' => 5,
        ], null, null, false);
    }

    private function extractGatewayErrorMessage(mixed $decoded, string $fallback): string
    {
        if (! is_array($decoded)) {
            return $fallback;
        }

        if (isset($decoded['error_messages']) && is_array($decoded['error_messages'])) {
            $messages = array_values(array_filter(array_map(
                static fn (mixed $item): string => is_string($item) ? trim($item) : '',
                $decoded['error_messages'],
            )));
            if ($messages !== []) {
                return implode('; ', $messages);
            }
        }

        if (is_string($decoded['status_message'] ?? null) && trim($decoded['status_message']) !== '') {
            return trim($decoded['status_message']);
        }

        return $fallback;
    }
}
