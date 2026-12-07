<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\Support\HttpRequestSupport;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AdminReviewController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function index(): ResponseInterface
    {
        $result = Services::reviewService()->listAdminReviews([
            'page'       => $this->request->getGet('page'),
            'per_page'   => $this->request->getGet('per_page'),
            'visibility' => $this->request->getGet('visibility'),
            'rating'     => $this->request->getGet('rating'),
            'product_id' => $this->request->getGet('product_id'),
            'q'          => $this->request->getGet('q'),
        ]);

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar ulasan pembeli berhasil diambil.',
                ['self' => '/api/v1/admin/reviews'],
            ),
        );
    }

    public function updateVisibility(string $reviewId): ResponseInterface
    {
        $parsedId = HttpRequestSupport::parsePositiveId($reviewId, 'Ulasan');
        $payload  = HttpRequestSupport::decodeJsonObjectBody((string) $this->request->getBody());
        $ownerId  = $this->requireAuthenticatedUser()->id;

        if (! array_key_exists('is_hidden', $payload) || ! is_bool($payload['is_hidden'])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Field is_hidden wajib berupa boolean.',
                422,
                ['is_hidden' => 'Field is_hidden wajib berupa true atau false.'],
            );
        }

        $updated = Services::reviewService()->moderateVisibility(
            $ownerId,
            $parsedId,
            $payload['is_hidden'],
            $payload['hidden_reason'] ?? null,
        );

        $msg = $updated['is_hidden']
            ? 'Ulasan berhasil disembunyikan dari etalase publik.'
            : 'Ulasan berhasil ditampilkan kembali ke etalase publik.';

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $updated,
                $msg,
                200,
                ['self' => "/api/v1/admin/owner/reviews/{$parsedId}/visibility"],
            ),
        );
    }
}
