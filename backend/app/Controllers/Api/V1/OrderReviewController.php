<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Exceptions\ApiDomainException;
use App\Services\Support\HttpRequestSupport;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\Files\UploadedFile;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class OrderReviewController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function create(string $orderId, string $orderItemId): ResponseInterface
    {
        $parsedOrderId = HttpRequestSupport::parsePositiveId($orderId, 'Pesanan');
        $parsedItemId  = HttpRequestSupport::parsePositiveId($orderItemId, 'Item pesanan');
        $userId        = $this->requireAuthenticatedUser()->id;

        /** @var IncomingRequest $request */
        $request     = $this->request;
        $contentType = strtolower((string) $request->getHeaderLine('Content-Type'));
        $files       = $request->getFiles();

        $isJsonMode = str_contains($contentType, 'application/json');
        $postData   = $request->getPost();
        $isFormMode = ! $isJsonMode && (
            $files !== []
            || (is_array($postData) && $postData !== [])
            || str_contains($contentType, 'multipart/form-data')
            || str_contains($contentType, 'application/x-www-form-urlencoded')
        );

        if ($isJsonMode) {
            $payload           = HttpRequestSupport::decodeJsonObjectBody((string) $request->getBody());
            $rawRating         = $payload['rating'] ?? null;
            $rawComment        = $payload['comment'] ?? null;
            $uploadedImages    = [];
            $allowStringRating = false;
        } elseif ($isFormMode) {
            $contentLength = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
            if ($contentLength > 1024 && str_contains($contentType, 'multipart/form-data') && (! is_array($postData) || $postData === []) && $files === []) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Ukuran berkas unggahan melebihi batas server.',
                    422,
                    ['images' => 'Total ukuran berkas yang diunggah melebihi batas server.'],
                );
            }

            $rawRating         = $request->getPost('rating');
            $rawComment        = $request->getPost('comment');
            $uploadedImages    = $this->extractReviewImages($files);
            $allowStringRating = true;
        } else {
            throw new ApiDomainException(
                'BAD_REQUEST',
                'Payload ulasan wajib berformat application/json atau multipart/form-data.',
                400,
            );
        }

        $created = Services::reviewService()->submitReview(
            $userId,
            $parsedOrderId,
            $parsedItemId,
            $rawRating,
            $rawComment,
            $uploadedImages,
            $allowStringRating,
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $created,
                'Ulasan produk berhasil dikirim.',
                201,
                ['self' => "/api/v1/orders/{$parsedOrderId}/items/{$parsedItemId}/review"],
            ),
        );
    }

    /**
     * @param array<string, mixed> $files
     *
     * @return list<UploadedFile>
     */
    private function extractReviewImages(array $files): array
    {
        if ($files === []) {
            return [];
        }

        foreach (array_keys($files) as $key) {
            if ($key !== 'images') {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Field berkas unggahan tidak dikenal. Gunakan field images.',
                    422,
                    ['images' => 'Gunakan field images untuk mengunggah foto ulasan.'],
                );
            }
        }

        $rawEntry = $files['images'];
        $list     = [];
        if ($rawEntry instanceof UploadedFile) {
            $list[] = $rawEntry;
        } elseif (is_array($rawEntry)) {
            foreach ($rawEntry as $item) {
                if (! ($item instanceof UploadedFile)) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Format array unggahan foto tidak valid.',
                        422,
                        ['images' => 'Field images harus berupa daftar berkas foto datar (maks. 3 berkas).'],
                    );
                }
                $list[] = $item;
            }
        } else {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Format berkas unggahan foto tidak valid.',
                422,
                ['images' => 'Field images tidak valid.'],
            );
        }

        $validFiles = [];
        foreach ($list as $file) {
            if ($file->getError() === UPLOAD_ERR_NO_FILE) {
                continue;
            }
            $validFiles[] = $file;
        }

        return $validFiles;
    }
}
