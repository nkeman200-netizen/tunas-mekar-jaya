<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class StoreHelpController extends BaseController
{
    use ApiResponseTrait;

    public function index(): ResponseInterface
    {
        $data = Services::storeHelpService()->getPublicHelp();

        return $this->respondSuccess(
            $data,
            'Informasi bantuan toko berhasil dimuat.',
            200,
            ['self' => '/api/v1/store/help'],
        )->setHeader('Cache-Control', 'public, max-age=300');
    }
}
