<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminStoreSettingsController extends BaseController
{
    use ApiResponseTrait;

    public function show(): ResponseInterface
    {
        $data = Services::adminStoreSettingsService()->getSettings();

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                'Pengaturan toko berhasil dimuat.',
                200,
                ['self' => '/api/v1/admin/store-settings'],
            ),
        );
    }

    public function update(): ResponseInterface
    {
        $payload = $this->extractJsonPayload();
        $data    = Services::adminStoreSettingsService()->updateSettings($payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                'Pengaturan toko berhasil diperbarui.',
                200,
                ['self' => '/api/v1/admin/store-settings'],
            ),
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function extractJsonPayload(): array
    {
        try {
            $decoded = $this->request->getJSON(true);
        } catch (HTTPException) {
            throw new ApiDomainException('BAD_REQUEST', 'Body JSON tidak valid.', 400);
        }

        if (! is_array($decoded) || (array_is_list($decoded) && $decoded !== [])) {
            throw new ApiDomainException('BAD_REQUEST', 'Body permintaan wajib berupa objek JSON.', 400);
        }

        /** @var array<string, mixed> $decoded */
        return $decoded;
    }

    private function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->setHeader('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
            ->setHeader('Pragma', 'no-cache');
    }
}
