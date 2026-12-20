<?php

declare(strict_types=1);

namespace App\Services\Shipping;

use Config\Services;
use Throwable;

final class RajaOngkirShippingRateGateway implements ShippingRateGatewayInterface
{
    private const DEFAULT_BASE_URL = 'https://rajaongkir.komerce.id/api/v1';
    private const PLACEHOLDER_KEY  = 'REPLACE_ME_KOMERCE_API_KEY';

    private string $apiKey;
    private string $baseUrl;
    private ?\CodeIgniter\HTTP\CURLRequest $httpClient;

    public function __construct(
        ?string $apiKey = null,
        ?string $baseUrl = null,
        ?\CodeIgniter\HTTP\CURLRequest $httpClient = null,
    ) {
        $rawKey  = $apiKey ?? (string) env('RAJAONGKIR_API_KEY', '');
        $rawBase = $baseUrl ?? (string) env('RAJAONGKIR_BASE_URL', '');

        $this->apiKey     = trim($rawKey);
        $cleanBase        = trim($rawBase);
        $this->baseUrl    = rtrim($cleanBase !== '' ? $cleanBase : self::DEFAULT_BASE_URL, '/');
        $this->httpClient = $httpClient;
    }

    public function calculateDomesticDistrictRates(
        int $originSubdistrictId,
        int $destinationSubdistrictId,
        int $weightGrams,
        array $couriers = ['jne', 'jnt', 'sicepat'],
    ): array {
        if ($this->apiKey === '' || $this->apiKey === self::PLACEHOLDER_KEY) {
            throw new ShippingRateGatewayException('Konfigurasi kredensial layanan cek ongkir RajaOngkir belum diatur.');
        }

        $normalizedCouriers = array_values(array_unique(array_filter(
            array_map(static fn (string $c): string => strtolower(trim($c)), $couriers),
            static fn (string $c): bool => $c !== '',
        )));
        if ($normalizedCouriers === []) {
            $normalizedCouriers = ['jne', 'jnt', 'sicepat'];
        }

        $client = $this->httpClient ?? Services::curlrequest([
            'http_errors'     => false,
            'timeout'         => 12,
            'connect_timeout' => 5,
        ], null, null, false);

        try {
            $response = $client->post($this->baseUrl . '/calculate/district/domestic-cost', [
                'headers' => [
                    'Key'    => $this->apiKey,
                    'Accept' => 'application/json',
                ],
                'form_params' => [
                    'origin'      => (string) $originSubdistrictId,
                    'destination' => (string) $destinationSubdistrictId,
                    'weight'      => (string) max(1, $weightGrams),
                    'courier'     => implode(':', $normalizedCouriers),
                    'price'       => 'lowest',
                ],
            ]);
        } catch (Throwable) {
            throw new ShippingRateGatewayException('Gagal menghubungi layanan cek ongkir RajaOngkir.');
        }

        $statusCode = $response->getStatusCode();
        if ($statusCode < 200 || $statusCode >= 300) {
            throw new ShippingRateGatewayException("Layanan cek ongkir mengembalikan status HTTP {$statusCode}.");
        }

        $decoded = json_decode((string) $response->getBody(), true);
        if (! is_array($decoded) || ! isset($decoded['data']) || ! is_array($decoded['data'])) {
            throw new ShippingRateGatewayException('Format respons layanan cek ongkir tidak valid.');
        }

        $rates = [];
        foreach ($decoded['data'] as $entry) {
            if (! is_array($entry)) {
                continue;
            }

            $code    = strtolower(trim((string) ($entry['code'] ?? '')));
            $name    = trim((string) ($entry['name'] ?? strtoupper($code)));
            $service = trim((string) ($entry['service'] ?? ''));
            $desc    = trim((string) ($entry['description'] ?? ''));
            $cost    = isset($entry['cost']) && is_numeric($entry['cost']) ? (int) $entry['cost'] : -1;
            $etd     = trim((string) ($entry['etd'] ?? ''));

            if ($code === '' || $service === '' || $cost < 0) {
                continue;
            }

            $rates[] = [
                'courier_code' => $code,
                'courier_name' => $name !== '' ? $name : strtoupper($code),
                'service'      => $service,
                'description'  => $desc,
                'cost'         => $cost,
                'etd'          => $etd,
            ];
        }

        return $rates;
    }
}
