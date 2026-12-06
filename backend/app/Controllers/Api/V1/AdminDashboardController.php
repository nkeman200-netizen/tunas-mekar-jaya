<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminDashboardController extends BaseController
{
    use ApiResponseTrait;

    public function index(): ResponseInterface
    {
        $summary = Services::adminDashboardService()->getSummary();

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $summary,
                'Ringkasan dashboard operasional berhasil dimuat.',
                200,
                ['self' => '/api/v1/admin/dashboard'],
            ),
        );
    }

    private function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->setHeader('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
            ->setHeader('Pragma', 'no-cache');
    }
}
