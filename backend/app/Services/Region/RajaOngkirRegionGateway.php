<?php

declare(strict_types=1);

namespace App\Services\Region;

use Config\Services;
use Throwable;

final class RajaOngkirRegionGateway implements RegionGatewayInterface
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

    public function fetchProvinces(): array
    {
        return $this->requestRegionList('/destination/province');
    }

    public function fetchCities(int $provinceId): array
    {
        return $this->requestRegionList('/destination/city/' . $provinceId);
    }

    public function fetchSubdistricts(int $cityId): array
    {
        return $this->requestRegionList('/destination/district/' . $cityId);
    }

    /**
     * @return list<array{id: int, name: string}>
     */
    private function requestRegionList(string $path): array
    {
        if ($this->apiKey === '' || $this->apiKey === self::PLACEHOLDER_KEY) {
            throw new RegionGatewayException('Konfigurasi kredensial layanan wilayah RajaOngkir belum diatur.');
        }

        $client = $this->httpClient ?? Services::curlrequest([
            'http_errors'     => false,
            'timeout'         => 10,
            'connect_timeout' => 5,
        ], null, null, false);

        try {
            $response = $client->get($this->baseUrl . $path, [
                'headers' => [
                    'Key'    => $this->apiKey,
                    'Accept' => 'application/json',
                ],
            ]);
        } catch (Throwable) {
            throw new RegionGatewayException('Gagal menghubungi layanan data wilayah RajaOngkir.');
        }

        $statusCode = $response->getStatusCode();
        if ($statusCode < 200 || $statusCode >= 300) {
            throw new RegionGatewayException("Layanan data wilayah mengembalikan status HTTP {$statusCode}.");
        }

        $decoded = json_decode((string) $response->getBody(), true);
        if (! is_array($decoded) || ! isset($decoded['data']) || ! is_array($decoded['data'])) {
            throw new RegionGatewayException('Format respons layanan data wilayah tidak valid.');
        }

        $items = [];
        foreach ($decoded['data'] as $entry) {
            if (! is_array($entry)) {
                continue;
            }

            $id   = isset($entry['id']) && is_numeric($entry['id']) ? (int) $entry['id'] : 0;
            $name = isset($entry['name']) && is_string($entry['name']) ? trim($entry['name']) : '';

            if ($id > 0 && $name !== '') {
                $items[] = [
                    'id'   => $id,
                    'name' => $name,
                ];
            }
        }

        return $items;
    }
}
