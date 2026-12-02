<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\DatabaseHealthException;
use App\Services\HealthService;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;

final class HealthController extends BaseController
{
    use ApiResponseTrait;

    private const HEALTH_ETAG = 'W/"health-v1-1.0.0"';

    public function index(): ResponseInterface
    {
        try {
            $healthService = new HealthService();
            $data          = $healthService->check();

            return $this->respondSuccess(
                $data,
                'Tunas Mekar Jaya API is healthy',
                200,
                ['self' => '/api/v1/health'],
            )
                ->removeHeader('Cache-Control')
                ->setHeader('Cache-Control', 'no-store')
                ->setHeader('ETag', self::HEALTH_ETAG);
        } catch (DatabaseHealthException $e) {
            return $this->respondError(
                'SERVICE_UNAVAILABLE',
                $e->getMessage(),
                503,
            )
                ->removeHeader('Cache-Control')
                ->setHeader('Cache-Control', 'no-store');
        }
    }
}
