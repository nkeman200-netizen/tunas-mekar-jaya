<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\AdminJsonRequestTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminCategoryController extends BaseController
{
    use ApiResponseTrait;
    use AdminJsonRequestTrait;

    public function index(): ResponseInterface
    {
        $items = Services::adminCategoryService()->listAll();

        return $this->respondSuccess(
            $items,
            'Daftar kategori berhasil dimuat.',
            200,
            ['self' => '/api/v1/admin/categories'],
        );
    }

    public function create(): ResponseInterface
    {
        $input   = $this->validateCategoryPayload();
        $created = Services::adminCategoryService()->create($input);

        return $this->respondSuccess(
            $created,
            'Kategori berhasil ditambahkan.',
            201,
            ['self' => '/api/v1/admin/categories/' . $created['id']],
        );
    }

    public function update(string $id): ResponseInterface
    {
        $categoryId = $this->parsePositivePathId($id, 'Kategori');
        $input      = $this->validateCategoryPayload();
        $updated    = Services::adminCategoryService()->update($categoryId, $input);

        return $this->respondSuccess(
            $updated,
            'Kategori berhasil diperbarui.',
            200,
            ['self' => '/api/v1/admin/categories/' . $categoryId],
        );
    }

    public function delete(string $id): ResponseInterface
    {
        $categoryId = $this->parsePositivePathId($id, 'Kategori');
        Services::adminCategoryService()->delete($categoryId);

        return $this->respondSuccess(
            ['id' => $categoryId, 'deleted' => true],
            'Kategori berhasil dihapus.',
            200,
            ['self' => '/api/v1/admin/categories/' . $categoryId],
        );
    }

    /**
     * @return array{name: string, description: ?string, is_active: bool}
     */
    private function validateCategoryPayload(): array
    {
        $raw    = $this->parseJsonObjectBody();
        $errors = [];

        $name        = $this->extractRequiredString($raw, 'name', 'Nama kategori', 2, 100, $errors);
        $description = $this->extractOptionalNullableString($raw, 'description', 'Deskripsi kategori', 500, $errors);
        $isActive    = $this->extractOptionalBool($raw, 'is_active', 'Status aktif', true, $errors);

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Validasi input kategori gagal.', 422, $errors);
        }

        return [
            'name'        => $name,
            'description' => $description,
            'is_active'   => $isActive,
        ];
    }
}
