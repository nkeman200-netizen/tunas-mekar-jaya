<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class CustomerFavoriteController extends BaseController
{
    use ApiResponseTrait;

    public function index(): ResponseInterface
    {
        $user   = $this->requireCustomer();
        $result = Services::customerFavoriteService()->listFavorites(
            $user->id,
            (int) ($this->request->getGet('page') ?? 1),
            (int) ($this->request->getGet('per_page') ?? 20),
        );

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar produk favorit berhasil dimuat.',
                ['self' => '/api/v1/favorites'],
            ),
        );
    }

    public function add(string $productId): ResponseInterface
    {
        $user = $this->requireCustomer();
        $id   = $this->parsePositiveId($productId);
        $data = Services::customerFavoriteService()->addFavorite($user->id, $id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                [
                    'product_id'   => $data['product_id'],
                    'is_favorited' => $data['is_favorited'],
                ],
                $data['created']
                    ? 'Produk berhasil ditambahkan ke favorit.'
                    : 'Produk sudah ada di daftar favorit.',
                $data['created'] ? 201 : 200,
                ['self' => '/api/v1/favorites/' . $id],
            ),
        );
    }

    public function remove(string $productId): ResponseInterface
    {
        $user = $this->requireCustomer();
        $id   = $this->parsePositiveId($productId);
        $data = Services::customerFavoriteService()->removeFavorite($user->id, $id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $data,
                'Produk berhasil dihapus dari favorit.',
                200,
                ['self' => '/api/v1/favorites/' . $id],
            ),
        );
    }

    private function requireCustomer(): \App\DTO\AuthenticatedUser
    {
        $user = Services::authContext()->user($this->request);
        if ($user === null) {
            throw new ApiDomainException('UNAUTHORIZED', 'Token autentikasi wajib disertakan.', 401);
        }

        return $user;
    }

    private function parsePositiveId(string $raw): int
    {
        if (preg_match('/^\d+$/', $raw) !== 1) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }
        $parsed = filter_var($raw, FILTER_VALIDATE_INT);
        if ($parsed === false || $parsed <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        return $parsed;
    }

    private function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->setHeader('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
            ->setHeader('Pragma', 'no-cache');
    }
}
