<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Services\Region\RajaOngkirRegionGateway;
use App\Services\Region\RegionGatewayException;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\Test\CIUnitTestCase;
use RuntimeException;

final class RajaOngkirRegionGatewayTest extends CIUnitTestCase
{
    public function testFailsFastWhenApiKeyEmptyOrPlaceholder(): void
    {
        $mockClient = $this->createMock(CURLRequest::class);
        $mockClient->expects($this->never())->method('get');

        foreach (['', '   ', 'REPLACE_ME_KOMERCE_API_KEY'] as $badKey) {
            $gateway = new RajaOngkirRegionGateway($badKey, 'https://rajaongkir.komerce.id/api/v1', $mockClient);

            try {
                $gateway->fetchProvinces();
                $this->fail('API key kosong/placeholder wajib ditolak fail-fast.');
            } catch (RegionGatewayException $e) {
                $this->assertStringNotContainsString('REPLACE_ME_KOMERCE_API_KEY', $e->getMessage());
            }
        }
    }

    public function testFetchesProvincesCitiesAndSubdistrictsWithExpectedPathsAndHeaders(): void
    {
        $capturedRequests = [];

        $mockResponse = $this->createMock(ResponseInterface::class);
        $mockResponse->method('getStatusCode')->willReturn(200);
        $mockResponse->method('getBody')->willReturn(json_encode([
            'meta' => ['code' => 200, 'status' => 'success'],
            'data' => [
                ['id' => '10', 'name' => ' JAWA TENGAH '],
                ['id' => 0, 'name' => 'INVALID'],
            ],
        ], JSON_THROW_ON_ERROR));

        $mockClient = $this->createMock(CURLRequest::class);
        $mockClient->method('get')
            ->willReturnCallback(static function (string $url, array $options) use (&$capturedRequests, $mockResponse): ResponseInterface {
                $capturedRequests[] = ['url' => $url, 'options' => $options];

                return $mockResponse;
            });

        $gateway = new RajaOngkirRegionGateway('secret-komerce-key', 'https://rajaongkir.komerce.id/api/v1/', $mockClient);

        $provinces    = $gateway->fetchProvinces();
        $cities       = $gateway->fetchCities(10);
        $subdistricts = $gateway->fetchSubdistricts(101);

        $this->assertSame([['id' => 10, 'name' => 'JAWA TENGAH']], $provinces);
        $this->assertSame([['id' => 10, 'name' => 'JAWA TENGAH']], $cities);
        $this->assertSame([['id' => 10, 'name' => 'JAWA TENGAH']], $subdistricts);

        $this->assertCount(3, $capturedRequests);
        $this->assertSame('https://rajaongkir.komerce.id/api/v1/destination/province', $capturedRequests[0]['url']);
        $this->assertSame('https://rajaongkir.komerce.id/api/v1/destination/city/10', $capturedRequests[1]['url']);
        $this->assertSame('https://rajaongkir.komerce.id/api/v1/destination/district/101', $capturedRequests[2]['url']);
        $this->assertSame('secret-komerce-key', $capturedRequests[0]['options']['headers']['Key'] ?? null);
    }

    public function testWrapsNon2xxMalformedJsonAndNetworkExceptionsWithoutLeakingApiKey(): void
    {
        $secretKey = 'rahasia-super-komerce-999';

        // 1. Non-2xx status
        $errResp = $this->createMock(ResponseInterface::class);
        $errResp->method('getStatusCode')->willReturn(502);
        $errResp->method('getBody')->willReturn('Bad Gateway upstream detail');

        $clientErr = $this->createMock(CURLRequest::class);
        $clientErr->method('get')->willReturn($errResp);

        try {
            (new RajaOngkirRegionGateway($secretKey, null, $clientErr))->fetchCities(10);
            $this->fail('Status non-2xx wajib melempar RegionGatewayException.');
        } catch (RegionGatewayException $e) {
            $this->assertStringNotContainsString($secretKey, $e->getMessage());
            $this->assertStringNotContainsString('Bad Gateway upstream detail', $e->getMessage());
        }

        // 2. Malformed JSON
        $badJsonResp = $this->createMock(ResponseInterface::class);
        $badJsonResp->method('getStatusCode')->willReturn(200);
        $badJsonResp->method('getBody')->willReturn('{rusak');

        $clientBadJson = $this->createMock(CURLRequest::class);
        $clientBadJson->method('get')->willReturn($badJsonResp);

        try {
            (new RajaOngkirRegionGateway($secretKey, null, $clientBadJson))->fetchProvinces();
            $this->fail('JSON malformed wajib melempar RegionGatewayException.');
        } catch (RegionGatewayException $e) {
            $this->assertStringNotContainsString($secretKey, $e->getMessage());
        }

        // 3. Network Throwable
        $clientThrow = $this->createMock(CURLRequest::class);
        $clientThrow->method('get')->willThrowException(new RuntimeException('cURL error 28 with ' . $secretKey));

        try {
            (new RajaOngkirRegionGateway($secretKey, null, $clientThrow))->fetchSubdistricts(101);
            $this->fail('Throwable koneksi wajib dibungkus RegionGatewayException.');
        } catch (RegionGatewayException $e) {
            $this->assertStringNotContainsString($secretKey, $e->getMessage());
            $this->assertStringNotContainsString('cURL error 28', $e->getMessage());
        }
    }

    public function testDefaultCurlClientInstantiatesWithoutTypeError(): void
    {
        $gateway = new RajaOngkirRegionGateway('test-komerce-key', 'http://127.0.0.1:1');

        $this->expectException(RegionGatewayException::class);
        $gateway->fetchProvinces();
    }
}
