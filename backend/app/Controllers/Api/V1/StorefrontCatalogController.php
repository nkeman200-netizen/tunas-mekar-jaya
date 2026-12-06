<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Models\UserModel;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;
use Throwable;

final class StorefrontCatalogController extends BaseController
{
    use ApiResponseTrait;

    public function categories(): ResponseInterface
    {
        $items = Services::storefrontCatalogService()->listActiveCategories();

        return $this->respondSuccess(
            $items,
            'Daftar kategori etalase berhasil dimuat.',
            200,
            ['self' => '/api/v1/categories'],
        );
    }

    public function highlights(): ResponseInterface
    {
        $customerId = $this->resolveOptionalCustomerId();
        $data       = Services::storefrontCatalogService()->getHighlights($customerId);

        return $this->respondSuccess(
            $data,
            'Ringkasan etalase beranda berhasil dimuat.',
            200,
            ['self' => '/api/v1/products/highlights'],
        )->setHeader('Vary', 'Authorization');
    }

    public function products(): ResponseInterface
    {
        $customerId = $this->resolveOptionalCustomerId();
        $result     = Services::storefrontCatalogService()->listProducts([
            'page'           => $this->request->getGet('page'),
            'per_page'       => $this->request->getGet('per_page'),
            'search'         => $this->request->getGet('search'),
            'category_id'    => $this->request->getGet('category_id'),
            'growing_medium' => $this->request->getGet('growing_medium'),
            'min_price'      => $this->request->getGet('min_price'),
            'max_price'      => $this->request->getGet('max_price'),
            'sort'           => $this->request->getGet('sort'),
        ], $customerId);

        return $this->respondPaginated(
            $result['items'],
            $result['page'],
            $result['per_page'],
            $result['total'],
            'Daftar produk etalase berhasil dimuat.',
            ['self' => '/api/v1/products'],
        )->setHeader('Vary', 'Authorization');
    }

    public function show(string $idOrSlug): ResponseInterface
    {
        $customerId = $this->resolveOptionalCustomerId();
        $data       = Services::storefrontCatalogService()->getProductDetail($idOrSlug, $customerId);

        return $this->respondSuccess(
            $data,
            'Detail produk berhasil dimuat.',
            200,
            ['self' => '/api/v1/products/' . $data['slug']],
        )->setHeader('Vary', 'Authorization');
    }

    /**
     * Membaca Bearer JWT secara opsional untuk menandai `is_favorited` milik Customer.
     * Jika tidak ada token atau token kedaluwarsa, tetap izinkan akses publik sebagai Guest.
     */
    private function resolveOptionalCustomerId(): ?int
    {
        $header = trim($this->request->getHeaderLine('Authorization'));
        if ($header === '' || ! str_starts_with(strtolower($header), 'bearer ')) {
            return null;
        }
        $token = trim(substr($header, 7));
        if ($token === '') {
            return null;
        }

        try {
            $claims = Services::jwtService()->decodeAccessToken($token);
            $userId = (int) ($claims['sub'] ?? 0);
            $tv     = (int) ($claims['tv'] ?? 0);
            if ($userId <= 0) {
                return null;
            }
            $row = (new UserModel())->find($userId);
            if (
                ! is_array($row)
                || (string) ($row['role'] ?? '') !== 'customer'
                || (int) ($row['is_active'] ?? 0) !== 1
                || (int) ($row['token_version'] ?? 0) !== $tv
            ) {
                return null;
            }

            return $userId;
        } catch (Throwable) {
            return null;
        }
    }
}
