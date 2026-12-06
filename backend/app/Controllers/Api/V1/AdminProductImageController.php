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

final class AdminProductImageController extends BaseController
{
    use ApiResponseTrait;
    use AdminJsonRequestTrait;

    public function upload(string $id): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        /** @var IncomingRequest $request */
        $request = $this->request;
        $file    = $request->getFile('image');

        if ($file === null) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Berkas gambar wajib diunggah pada field image.',
                422,
                ['image' => 'Berkas gambar wajib disertakan.'],
            );
        }

        $rawPrimary     = $request->getPost('is_primary');
        $requestPrimary = false;
        if ($rawPrimary !== null && $rawPrimary !== '') {
            $normalized = is_string($rawPrimary) ? strtolower(trim($rawPrimary)) : '';
            if (! in_array($normalized, ['true', 'false', '1', '0'], true)) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Field is_primary harus berupa true atau false.',
                    422,
                    ['is_primary' => 'Field is_primary harus berupa true atau false.'],
                );
            }
            $requestPrimary = in_array($normalized, ['true', '1'], true);
        }

        $created = Services::adminProductImageService()->uploadImage($productId, $file, $requestPrimary);

        return $this->respondSuccess(
            $created,
            'Foto produk berhasil diunggah.',
            201,
            ['self' => "/api/v1/admin/products/{$productId}/images/{$created['id']}"],
        );
    }

    public function setPrimary(string $id, string $imageId): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $imgId     = $this->parsePositivePathId($imageId, 'Foto produk');
        $updated   = Services::adminProductImageService()->setPrimary($productId, $imgId);

        return $this->respondSuccess(
            $updated,
            'Foto utama produk berhasil diperbarui.',
            200,
            ['self' => "/api/v1/admin/products/{$productId}/images/{$imgId}/primary"],
        );
    }

    public function delete(string $id, string $imageId): ResponseInterface
    {
        $productId = $this->parsePositivePathId($id, 'Produk');
        $imgId     = $this->parsePositivePathId($imageId, 'Foto produk');
        Services::adminProductImageService()->deleteImage($productId, $imgId);

        return $this->respondSuccess(
            ['id' => $imgId, 'product_id' => $productId, 'deleted' => true],
            'Foto produk berhasil dihapus.',
            200,
            ['self' => "/api/v1/admin/products/{$productId}/images/{$imgId}"],
        );
    }
}
