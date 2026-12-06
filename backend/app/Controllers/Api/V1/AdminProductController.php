<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\AdminJsonRequestTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminProductController extends BaseController
{
    use ApiResponseTrait;
    use AdminJsonRequestTrait;

    /** @var list<string> */
    private const ALLOWED_STATUSES = ['all', 'active', 'inactive', 'archived'];

    public function index(): ResponseInterface
    {
        $filters = $this->validateListQuery();
        $result  = Services::adminProductService()->listPaginated($filters);

        return $this->respondPaginated(
            $result['items'],
            $result['page'],
            $result['per_page'],
            $result['total'],
            'Daftar katalog produk berhasil dimuat.',
            ['self' => '/api/v1/admin/products'],
        );
    }

    public function show(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $product   = Services::adminProductService()->getById($productId);

        return $this->respondSuccess(
            $product,
            'Detail produk berhasil dimuat.',
            200,
            ['self' => '/api/v1/admin/products/' . $productId],
        );
    }

    public function create(): ResponseInterface
    {
        $input   = $this->validateProductPayload();
        $created = Services::adminProductService()->create($input);

        return $this->respondSuccess(
            $created,
            'Produk berhasil ditambahkan.',
            201,
            ['self' => '/api/v1/admin/products/' . $created['id']],
        );
    }

    public function update(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $input     = $this->validateProductPayload();
        $updated   = Services::adminProductService()->update($productId, $input);

        return $this->respondSuccess(
            $updated,
            'Produk berhasil diperbarui.',
            200,
            ['self' => '/api/v1/admin/products/' . $productId],
        );
    }

    public function updateStock(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $raw       = $this->parseJsonObjectBody();
        $errors    = [];
        $stock     = $this->extractRequiredInt($raw, 'stock', 'Stok', 0, 1000000, $errors);

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Validasi stok gagal.', 422, $errors);
        }

        $updated = Services::adminProductService()->updateStock($productId, $stock);

        return $this->respondSuccess(
            $updated,
            'Stok produk berhasil diperbarui.',
            200,
            ['self' => '/api/v1/admin/products/' . $productId . '/stock'],
        );
    }

    public function delete(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $archived  = Services::adminProductService()->softDelete($productId);

        return $this->respondSuccess(
            $archived,
            'Produk berhasil diarsipkan.',
            200,
            ['self' => '/api/v1/admin/products/' . $productId],
        );
    }

    public function restore(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $restored  = Services::adminProductService()->restore($productId);

        return $this->respondSuccess(
            $restored,
            'Produk berhasil dipulihkan dari arsip.',
            200,
            ['self' => '/api/v1/admin/products/' . $productId . '/restore'],
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function validateProductPayload(): array
    {
        $raw    = $this->parseJsonObjectBody();
        $errors = [];

        $categoryId   = $this->extractRequiredInt($raw, 'category_id', 'Kategori', 1, PHP_INT_MAX, $errors);
        $name         = $this->extractRequiredString($raw, 'name', 'Nama produk', 2, 160, $errors);
        $description  = $this->extractRequiredString($raw, 'description', 'Deskripsi produk', 5, 5000, $errors);
        $price        = $this->extractRequiredInt($raw, 'price', 'Harga', 100, 1000000000, $errors);
        $stock        = $this->extractRequiredInt($raw, 'stock', 'Stok', 0, 1000000, $errors);
        $weightGrams  = $this->extractRequiredInt($raw, 'weight_grams', 'Berat (gram)', 1, 1000000, $errors);
        $potSize      = $this->extractOptionalNullableString($raw, 'pot_size', 'Ukuran pot', 60, $errors);
        $leafCond     = $this->extractOptionalNullableString($raw, 'leaf_condition', 'Kondisi daun', 120, $errors);
        $growingMed   = $this->extractOptionalNullableString($raw, 'growing_medium', 'Media tanam', 120, $errors);
        $careTips     = $this->extractOptionalNullableString($raw, 'care_tips', 'Tips perawatan', 3000, $errors);
        $protective   = $this->extractOptionalBool($raw, 'butuh_kemasan_protektif', 'Penanda kemasan protektif', false, $errors);
        $isActive     = $this->extractOptionalBool($raw, 'is_active', 'Status aktif', true, $errors);

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Validasi input produk gagal.', 422, $errors);
        }

        return [
            'category_id'             => $categoryId,
            'name'                    => $name,
            'description'             => $description,
            'price'                   => $price,
            'stock'                   => $stock,
            'weight_grams'            => $weightGrams,
            'pot_size'                => $potSize,
            'leaf_condition'          => $leafCond,
            'growing_medium'          => $growingMed,
            'care_tips'               => $careTips,
            'butuh_kemasan_protektif' => $protective,
            'is_active'               => $isActive,
        ];
    }

    /**
     * @return array{
     *     page: int,
     *     per_page: int,
     *     search: ?string,
     *     category_id: ?int,
     *     status: string,
     *     low_stock: bool
     * }
     */
    private function validateListQuery(): array
    {
        /** @var IncomingRequest $request */
        $request = $this->request;
        $errors  = [];

        $pageRaw    = $request->getGet('page');
        $perPageRaw = $request->getGet('per_page');
        $catRaw     = $request->getGet('category_id');
        $statusRaw  = $request->getGet('status');
        $searchRaw  = $request->getGet('search');
        $lowRaw     = $request->getGet('low_stock');

        $page = 1;
        if ($pageRaw !== null && $pageRaw !== '') {
            if (! is_string($pageRaw) || strlen($pageRaw) > 6 || preg_match('/^[1-9]\d*$/', $pageRaw) !== 1 || (int) $pageRaw > 100000) {
                $errors['page'] = 'Parameter page harus bernilai antara 1 hingga 100000.';
            } else {
                $page = (int) $pageRaw;
            }
        }

        $perPage = 20;
        if ($perPageRaw !== null && $perPageRaw !== '') {
            if (! is_string($perPageRaw) || preg_match('/^[1-9]\d*$/', $perPageRaw) !== 1 || (int) $perPageRaw > 50) {
                $errors['per_page'] = 'Parameter per_page harus bernilai antara 1 hingga 50.';
            } else {
                $perPage = (int) $perPageRaw;
            }
        }

        $categoryId = null;
        if ($catRaw !== null && $catRaw !== '') {
            if (! is_string($catRaw) || preg_match('/^[1-9]\d*$/', $catRaw) !== 1) {
                $errors['category_id'] = 'Parameter category_id harus berupa bilangan bulat positif.';
            } else {
                $categoryId = (int) $catRaw;
            }
        }

        $status = 'all';
        if ($statusRaw !== null && $statusRaw !== '') {
            $candidate = is_string($statusRaw) ? strtolower(trim($statusRaw)) : '';
            if (! in_array($candidate, self::ALLOWED_STATUSES, true)) {
                $errors['status'] = 'Parameter status harus salah satu dari: all, active, inactive, archived.';
            } else {
                $status = $candidate;
            }
        }

        $search = null;
        if ($searchRaw !== null && $searchRaw !== '') {
            if (! is_string($searchRaw)) {
                $errors['search'] = 'Parameter search harus berupa teks.';
            } else {
                $trimmed = trim($searchRaw);
                if (mb_strlen($trimmed) > 100) {
                    $errors['search'] = 'Parameter search maksimal 100 karakter.';
                } elseif ($trimmed !== '') {
                    $search = $trimmed;
                }
            }
        }

        $lowStock = false;
        if ($lowRaw !== null && $lowRaw !== '') {
            $normalized = is_string($lowRaw) ? strtolower(trim($lowRaw)) : '';
            if (! in_array($normalized, ['true', 'false', '1', '0'], true)) {
                $errors['low_stock'] = 'Parameter low_stock harus berupa true atau false.';
            } else {
                $lowStock = in_array($normalized, ['true', '1'], true);
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter query katalog tidak valid.', 422, $errors);
        }

        return [
            'page'        => $page,
            'per_page'    => $perPage,
            'search'      => $search,
            'category_id' => $categoryId,
            'status'      => $status,
            'low_stock'   => $lowStock,
        ];
    }
}
