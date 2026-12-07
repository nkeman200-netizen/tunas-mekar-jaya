<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class ProductReviewController extends BaseController
{
    use ApiResponseTrait;

    public function index(string $idOrSlug): ResponseInterface
    {
        $result = Services::reviewService()->listPublicProductReviews($idOrSlug, [
            'page'        => $this->request->getGet('page'),
            'per_page'    => $this->request->getGet('per_page'),
            'rating'      => $this->request->getGet('rating'),
            'with_photos' => $this->request->getGet('with_photos'),
        ]);

        return $this->respondPaginated(
            $result['items'],
            $result['page'],
            $result['per_page'],
            $result['total'],
            'Daftar ulasan produk berhasil diambil.',
            ['self' => '/api/v1/products/' . $result['product_slug'] . '/reviews'],
        );
    }
}
