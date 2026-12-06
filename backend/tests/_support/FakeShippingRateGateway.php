<?php

declare(strict_types=1);

namespace Tests\Support;

use App\Services\Shipping\ShippingRateGatewayException;
use App\Services\Shipping\ShippingRateGatewayInterface;

final class FakeShippingRateGateway implements ShippingRateGatewayInterface
{
    public bool $shouldFail = false;

    public string $failureMessage = 'Layanan cek ongkir RajaOngkir sedang tidak tersedia.';

    /** @var list<array{origin: int, destination: int, weight: int, couriers: list<string>}> */
    public array $calls = [];

    /** @var list<array{courier_code: string, courier_name: string, service: string, description: string, cost: int, etd: string}> */
    public array $rates = [
        [
            'courier_code' => 'jne',
            'courier_name' => 'JNE',
            'service'      => 'REG',
            'description'  => 'Layanan Reguler',
            'cost'         => 18000,
            'etd'          => '2-3 day',
        ],
        [
            'courier_code' => 'jne',
            'courier_name' => 'JNE',
            'service'      => 'YES',
            'description'  => 'Yakin Esok Sampai',
            'cost'         => 32000,
            'etd'          => '1-1 day',
        ],
        [
            'courier_code' => 'jnt',
            'courier_name' => 'J&T Express',
            'service'      => 'EZ',
            'description'  => 'Reguler',
            'cost'         => 20000,
            'etd'          => '2-3 day',
        ],
    ];

    public function calculateDomesticDistrictRates(
        int $originSubdistrictId,
        int $destinationSubdistrictId,
        int $weightGrams,
        array $couriers = ['jne', 'jnt', 'sicepat'],
    ): array {
        $this->calls[] = [
            'origin'      => $originSubdistrictId,
            'destination' => $destinationSubdistrictId,
            'weight'      => $weightGrams,
            'couriers'    => $couriers,
        ];

        if ($this->shouldFail) {
            throw new ShippingRateGatewayException($this->failureMessage);
        }

        $allowed = array_map('strtolower', $couriers);
        $result  = [];

        foreach ($this->rates as $rate) {
            if ($allowed !== [] && ! in_array(strtolower($rate['courier_code']), $allowed, true)) {
                continue;
            }
            $result[] = $rate;
        }

        return $result;
    }
}
