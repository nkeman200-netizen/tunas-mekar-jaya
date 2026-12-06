<?php

declare(strict_types=1);

namespace App\Services\Shipping;

interface ShippingRateGatewayInterface
{
    /**
     * Menghitung tarif ongkos kirim domestik tingkat Kecamatan (RajaOngkir Komerce V2).
     *
     * @param list<string> $couriers
     *
     * @return list<array{
     *     courier_code: string,
     *     courier_name: string,
     *     service: string,
     *     description: string,
     *     cost: int,
     *     etd: string
     * }>
     *
     * @throws ShippingRateGatewayException
     */
    public function calculateDomesticDistrictRates(
        int $originSubdistrictId,
        int $destinationSubdistrictId,
        int $weightGrams,
        array $couriers = ['jne', 'jnt', 'sicepat'],
    ): array;
}
