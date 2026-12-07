<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminOwnerReportController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function sales(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        if ($user->role !== 'owner') {
            throw new ApiDomainException(
                'FORBIDDEN',
                'Laporan ringkas penjualan hanya dapat diakses oleh Owner.',
                403,
            );
        }

        $report = Services::ownerSalesReportService()->getSalesReport([
            'period'     => $this->request->getGet('period'),
            'start_date' => $this->request->getGet('start_date'),
            'end_date'   => $this->request->getGet('end_date'),
        ]);

        return $this->respondSuccess(
            $report,
            'Laporan ringkas penjualan berhasil dimuat.',
            200,
            ['self' => '/api/v1/admin/owner/reports/sales'],
        )
            ->setHeader('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
            ->setHeader('Pragma', 'no-cache');
    }
}
