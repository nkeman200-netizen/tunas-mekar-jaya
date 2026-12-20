<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Services\Shipping\RajaOngkirShippingRateGateway;
use App\Services\Shipping\ShippingRateGatewayException;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\Response;
use CodeIgniter\Test\CIUnitTestCase;

final class RajaOngkirShippingRateGatewayTest extends CIUnitTestCase
{
    public function testFailsClosedWhenApiKeyMissingOrPlaceholder(): void
    {
        $gateway = new RajaOngkirShippingRateGateway('REPLACE_ME_KOMERCE_API_KEY');

        $this->expectException(ShippingRateGatewayException::class);
        $gateway->calculateDomesticDistrictRates(101, 202, 1000);
    }

    public function testParsesDomesticDistrictRatesFromKomerceV2Payload(): void
    {
        $mockClient = $this->createMock(CURLRequest::class);
        $mockResp   = $this->createMock(Response::class);
        $mockResp->method('getStatusCode')->willReturn(200);
        $mockResp->method('getBody')->willReturn(json_encode([
            'meta' => ['code' => 200, 'status' => 'success'],
            'data' => [
                [
                    'name'        => 'Jalur Nugraha Ekakurir (JNE)',
                    'code'        => 'jne',
                    'service'     => 'REG',
                    'description' => 'Layanan Reguler',
                    'cost'        => 22000,
                    'etd'         => '2-3 day',
                ],
                [
                    'name'        => 'J&T Express',
                    'code'        => 'jnt',
                    'service'     => 'EZ',
                    'description' => 'Reguler',
                    'cost'        => 24000,
                    'etd'         => '2-3 day',
                ],
            ],
        ], JSON_THROW_ON_ERROR));

        $mockClient->expects($this->once())
            ->method('post')
            ->with(
                'https://rajaongkir.komerce.id/api/v1/calculate/district/domestic-cost',
                $this->callback(static function (array $options): bool {
                    return ($options['headers']['Key'] ?? '') === 'test-key-123'
                        && ($options['form_params']['origin'] ?? '') === '1234'
                        && ($options['form_params']['destination'] ?? '') === '5678'
                        && ($options['form_params']['weight'] ?? '') === '1500'
                        && ($options['form_params']['courier'] ?? '') === 'jne:jnt';
                }),
            )
            ->willReturn($mockResp);

        $gateway = new RajaOngkirShippingRateGateway(
            'test-key-123',
            'https://rajaongkir.komerce.id/api/v1',
            $mockClient,
        );

        $rates = $gateway->calculateDomesticDistrictRates(1234, 5678, 1500, ['jne', 'jnt']);

        $this->assertCount(2, $rates);
        $this->assertSame('jne', $rates[0]['courier_code']);
        $this->assertSame('REG', $rates[0]['service']);
        $this->assertSame(22000, $rates[0]['cost']);
        $this->assertSame('2-3 day', $rates[0]['etd']);
    }

    public function testDefaultCurlClientInstantiatesWithoutTypeError(): void
    {
        $gateway = new RajaOngkirShippingRateGateway('test-key-123', 'http://127.0.0.1:1');

        $this->expectException(ShippingRateGatewayException::class);
        $gateway->calculateDomesticDistrictRates(101, 202, 1000);
    }
}
