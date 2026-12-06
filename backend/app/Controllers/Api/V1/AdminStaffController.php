<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminStaffController extends BaseController
{
    use ApiResponseTrait;

    public function index(): ResponseInterface
    {
        $result = Services::adminStaffService()->listStaff([
            'page'     => $this->request->getGet('page'),
            'per_page' => $this->request->getGet('per_page'),
            'status'   => $this->request->getGet('status'),
            'search'   => $this->request->getGet('search'),
        ]);

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar akun karyawan berhasil dimuat.',
                ['self' => '/api/v1/admin/staff'],
            ),
        );
    }

    public function create(): ResponseInterface
    {
        $payload = $this->extractJsonPayload();
        $data    = Services::adminStaffService()->createStaff($payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                'Akun karyawan berhasil dibuat.',
                201,
                ['self' => '/api/v1/admin/staff/' . $data['id']],
            ),
        );
    }

    public function update(string $id): ResponseInterface
    {
        $staffId = $this->parsePositiveId($id);
        $payload = $this->extractJsonPayload();
        $data    = Services::adminStaffService()->updateStaff($staffId, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                'Akun karyawan berhasil diperbarui.',
                200,
                ['self' => '/api/v1/admin/staff/' . $staffId],
            ),
        );
    }

    public function updateStatus(string $id): ResponseInterface
    {
        $staffId = $this->parsePositiveId($id);
        $payload = $this->extractJsonPayload();

        if (! array_key_exists('is_active', $payload) || ! is_bool($payload['is_active'])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Permintaan tidak valid. Periksa kembali field input Anda.',
                422,
                ['is_active' => 'Status is_active wajib berupa boolean (true/false).'],
            );
        }

        $data = Services::adminStaffService()->updateStaffStatus($staffId, $payload['is_active']);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                $payload['is_active']
                    ? 'Akun karyawan berhasil diaktifkan kembali.'
                    : 'Akun karyawan berhasil dinonaktifkan dan sesi dicabut.',
                200,
                ['self' => '/api/v1/admin/staff/' . $staffId . '/status'],
            ),
        );
    }

    private function parsePositiveId(string $raw): int
    {
        if (preg_match('/^\d+$/', $raw) !== 1) {
            throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
        }

        $parsed = filter_var($raw, FILTER_VALIDATE_INT);
        if ($parsed === false || $parsed <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Akun karyawan tidak ditemukan.', 404);
        }

        return $parsed;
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
