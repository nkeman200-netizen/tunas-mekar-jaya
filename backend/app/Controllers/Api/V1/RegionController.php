<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Validation\RegionQueryValidationRules;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class RegionController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function provinces(): ResponseInterface
    {
        $this->requireAuthenticatedUser();
        $data = Services::regionService()->getProvinces();

        return $this->respondSuccess(
            $data,
            'Daftar provinsi berhasil dimuat.',
            200,
            ['self' => '/api/v1/regions/provinces'],
        )->setHeader('Cache-Control', 'private, max-age=3600');
    }

    public function cities(): ResponseInterface
    {
        $this->requireAuthenticatedUser();
        $provinceId = RegionQueryValidationRules::parseRequiredPositiveInt(
            $this->request->getGet('province_id'),
            'province_id',
        );

        $data = Services::regionService()->getCities($provinceId);

        return $this->respondSuccess(
            $data,
            'Daftar kota/kabupaten berhasil dimuat.',
            200,
            ['self' => "/api/v1/regions/cities?province_id={$provinceId}"],
        )->setHeader('Cache-Control', 'private, max-age=3600');
    }

    public function subdistricts(): ResponseInterface
    {
        $this->requireAuthenticatedUser();
        $cityId = RegionQueryValidationRules::parseRequiredPositiveInt(
            $this->request->getGet('city_id'),
            'city_id',
        );
        $provinceId = RegionQueryValidationRules::parseOptionalPositiveInt(
            $this->request->getGet('province_id'),
            'province_id',
        );

        $data     = Services::regionService()->getSubdistricts($cityId, $provinceId);
        $selfPath = $provinceId !== null
            ? "/api/v1/regions/subdistricts?city_id={$cityId}&province_id={$provinceId}"
            : "/api/v1/regions/subdistricts?city_id={$cityId}";

        return $this->respondSuccess(
            $data,
            'Daftar kecamatan berhasil dimuat.',
            200,
            ['self' => $selfPath],
        )->setHeader('Cache-Control', 'private, max-age=3600');
    }
}
