<?php

declare(strict_types=1);

namespace App\Services\Review;

use App\DTO\ReviewDto;
use App\Exceptions\ApiDomainException;
use App\Models\ReviewImageModel;
use App\Models\ReviewModel;
use App\Services\Catalog\ProductImageStorageInterface;
use App\Services\Support\OrderQuerySupport;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use CodeIgniter\HTTP\Files\UploadedFile;
use Config\Database;
use Config\Services;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class ReviewService
{
    public const MAX_IMAGES_PER_REVIEW = 3;
    public const MAX_COMMENT_LENGTH    = 1000;

    /** @var BaseConnection<object, object> */
    private readonly BaseConnection $db;
    private readonly ProductImageStorageInterface $storage;
    private readonly ReviewModel $reviews;
    private readonly ReviewImageModel $reviewImages;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(
        ?ProductImageStorageInterface $storage = null,
        ?BaseConnection $db = null,
    ) {
        /** @var BaseConnection<object, object> $conn */
        $conn               = $db ?? Database::connect();
        $this->db           = $conn;
        $this->storage      = $storage ?? Services::reviewImageStorage();
        $this->reviews      = new ReviewModel($this->db);
        $this->reviewImages = new ReviewImageModel($this->db);
    }

    /**
     * @param list<UploadedFile> $files
     *
     * @return array<string, mixed>
     */
    public function submitReview(
        int $userId,
        int $orderId,
        int $orderItemId,
        mixed $rawRating,
        mixed $rawComment,
        array $files = [],
        bool $allowStringRating = false,
    ): array {
        if ($orderId <= 0) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }
        if ($orderItemId <= 0) {
            throw new ApiDomainException('ORDER_ITEM_NOT_FOUND', 'Item pesanan tidak ditemukan.', 404);
        }

        $errors  = [];
        $rating  = $this->parseRating($rawRating, $allowStringRating, $errors);
        $comment = $this->sanitizeComment($rawComment, $errors);

        if (count($files) > self::MAX_IMAGES_PER_REVIEW) {
            $errors['images'] = 'Maksimal 3 foto testimoni per item pesanan.';
        }

        if ($errors !== []) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Data ulasan tidak valid.',
                422,
                $errors,
            );
        }

        // Pre-check non-locking sebelum menulis file foto ke disk agar request duplikat/ilegal nol Disk I/O.
        $this->assertEligibleOrderItemPreCheck($userId, $orderId, $orderItemId);

        $storedUrls = [];

        try {
            foreach ($files as $file) {
                $storedUrls[] = $this->storeReviewPhotoOrThrow($file);
            }

            $nowSql = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');

            $this->db->resetTransStatus();
            $this->db->transBegin();
            $txActive = true;

            try {
                $order = $this->db->query(
                    'SELECT * FROM orders WHERE id = ? FOR UPDATE',
                    [$orderId],
                )->getRowArray();

                if (! is_array($order) || (int) $order['user_id'] !== $userId) {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
                }

                if ((string) $order['status'] !== 'completed') {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException(
                        'ORDER_NOT_COMPLETED',
                        'Ulasan hanya dapat dikirim untuk pesanan yang sudah berstatus Selesai.',
                        409,
                    );
                }

                $orderItem = $this->db->query(
                    'SELECT * FROM order_items WHERE id = ? AND order_id = ? FOR UPDATE',
                    [$orderItemId, $orderId],
                )->getRowArray();

                if (! is_array($orderItem)) {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException('ORDER_ITEM_NOT_FOUND', 'Item pesanan tidak ditemukan.', 404);
                }

                $productId = (int) $orderItem['product_id'];
                // Kunci baris produk SEBELUM non-locking SELECT pertama agar consistent read view pada REPEATABLE-READ segar (ADR-2026-12-07-H).
                $productRow = $this->db->query(
                    'SELECT id FROM products WHERE id = ? FOR UPDATE',
                    [$productId],
                )->getRowArray();

                if (! is_array($productRow)) {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException('PRODUCT_NOT_FOUND', 'Produk untuk item pesanan tidak ditemukan.', 404);
                }

                $existingReview = $this->db->query(
                    'SELECT id FROM reviews WHERE order_item_id = ? LIMIT 1',
                    [$orderItemId],
                )->getRowArray();

                if (is_array($existingReview)) {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException(
                        'REVIEW_ALREADY_EXISTS',
                        'Item pesanan ini sudah pernah Anda ulas sebelumnya.',
                        409,
                    );
                }

                $reviewId = $this->reviews->insert([
                    'order_id'      => $orderId,
                    'order_item_id' => $orderItemId,
                    'product_id'    => $productId,
                    'user_id'       => $userId,
                    'rating'        => $rating,
                    'comment'       => $comment,
                    'is_hidden'     => 0,
                    'created_at'    => $nowSql,
                    'updated_at'    => $nowSql,
                ], true);

                if ($reviewId === false) {
                    throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Gagal menyimpan ulasan produk.', 500);
                }

                foreach ($storedUrls as $idx => $url) {
                    $insertedImg = $this->reviewImages->insert([
                        'review_id'  => (int) $reviewId,
                        'image_url'  => $url,
                        'sort_order' => $idx,
                        'created_at' => $nowSql,
                    ], true);
                    if ($insertedImg === false) {
                        throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Gagal menyimpan foto ulasan.', 500);
                    }
                }

                $this->recalculateProductRatingLocked($productId, $nowSql);

                if ($this->db->transStatus() === false) {
                    $txActive = false;
                    $this->db->transRollback();

                    throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Gagal menyimpan ulasan produk.', 500);
                }

                $txActive = false;
                $this->db->transCommit();
            } catch (DatabaseException $dbEx) {
                if ($txActive) {
                    $this->db->transRollback();
                }
                if ($dbEx->getCode() === 1062 || str_contains(strtolower($dbEx->getMessage()), 'duplicate')) {
                    throw new ApiDomainException(
                        'REVIEW_ALREADY_EXISTS',
                        'Item pesanan ini sudah pernah Anda ulas sebelumnya.',
                        409,
                    );
                }
                log_message('error', "ReviewService::submitReview db error orderId={$orderId} itemId={$orderItemId}: {$dbEx->getMessage()}");

                throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Gagal menyimpan ulasan produk.', 500);
            } catch (ApiDomainException $domainEx) {
                if ($txActive) {
                    $this->db->transRollback();
                }
                throw $domainEx;
            } catch (Throwable $e) {
                if ($txActive) {
                    $this->db->transRollback();
                }
                log_message('error', "ReviewService::submitReview failed orderId={$orderId} itemId={$orderItemId}: {$e->getMessage()}");

                throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Gagal menyimpan ulasan produk.', 500);
            }
        } catch (Throwable $outer) {
            foreach ($storedUrls as $url) {
                $this->storage->delete($url);
            }
            throw $outer;
        }

        $createdRow = $this->reviews->find((int) $reviewId);
        if (! is_array($createdRow)) {
            throw new ApiDomainException('REVIEW_CREATE_FAILED', 'Ulasan tidak ditemukan setelah disimpan.', 500);
        }

        $imgMap = self::fetchReviewImagesMap($this->db, [(int) $reviewId]);

        return ReviewDto::forCustomerOrder($createdRow, $imgMap[(int) $reviewId] ?? []);
    }

    /**
     * @param array<string, mixed> $query
     *
     * @return array{
     *     items: list<array<string, mixed>>,
     *     page: int,
     *     per_page: int,
     *     total: int,
     *     product_slug: string
     * }
     */
    public function listPublicProductReviews(string $idOrSlug, array $query = []): array
    {
        $trimmed = trim($idOrSlug);
        if ($trimmed === '') {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $productBuilder = $this->db->table('products p')
            ->select('p.id, p.slug')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1);

        if (preg_match('/^\d+$/', $trimmed) === 1) {
            $id = filter_var($trimmed, FILTER_VALIDATE_INT);
            if ($id === false || $id <= 0) {
                throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
            }
            $productBuilder->where('p.id', $id);
        } else {
            $productBuilder->where('p.slug', $trimmed);
        }

        $product = $productBuilder->get()->getRowArray();
        if (! is_array($product)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $productId   = (int) $product['id'];
        $productSlug = (string) $product['slug'];

        $parsed     = OrderQuerySupport::parseListQuery($query, ['all'], 'Parameter filter ulasan tidak valid.');
        $errors     = [];
        $rating     = $this->parseOptionalRatingFilter($query['rating'] ?? null, $errors);
        $withPhotos = $this->parseOptionalBoolQuery($query['with_photos'] ?? null, 'with_photos', $errors);
        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter filter ulasan tidak valid.', 422, $errors);
        }

        $builder = $this->db->table('reviews r')
            ->select('r.*, u.name AS reviewer_name')
            ->join('users u', 'u.id = r.user_id', 'inner')
            ->where('r.product_id', $productId)
            ->where('r.is_hidden', 0);

        if ($rating !== null) {
            $builder->where('r.rating', $rating);
        }
        if ($withPhotos === true) {
            $builder->where('EXISTS (SELECT 1 FROM review_images ri WHERE ri.review_id = r.id)', null, false);
        }

        $total = $builder->countAllResults(false);
        $rows  = $builder->orderBy('r.created_at', 'DESC')
            ->orderBy('r.id', 'DESC')
            ->limit($parsed['per_page'], ($parsed['page'] - 1) * $parsed['per_page'])
            ->get()
            ->getResultArray();

        $reviewIds = array_map(static fn (array $r): int => (int) $r['id'], $rows);
        $imgMap    = self::fetchReviewImagesMap($this->db, $reviewIds);

        return [
            'items' => array_map(
                static fn (array $row): array => ReviewDto::forPublic($row, $imgMap[(int) $row['id']] ?? []),
                $rows,
            ),
            'page'         => $parsed['page'],
            'per_page'     => $parsed['per_page'],
            'total'        => $total,
            'product_slug' => $productSlug,
        ];
    }

    /**
     * @param array<string, mixed> $query
     *
     * @return array{
     *     items: list<array<string, mixed>>,
     *     page: int,
     *     per_page: int,
     *     total: int
     * }
     */
    public function listAdminReviews(array $query = []): array
    {
        $parsed     = OrderQuerySupport::parseListQuery($query, ['all'], 'Parameter filter ulasan admin tidak valid.');
        $errors     = [];
        $visibility = $this->parseVisibilityFilter($query['visibility'] ?? null, $errors);
        $rating     = $this->parseOptionalRatingFilter($query['rating'] ?? null, $errors);
        $productId  = $this->parseOptionalPositiveInt($query['product_id'] ?? null, 'product_id', $errors);
        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter filter ulasan admin tidak valid.', 422, $errors);
        }

        $builder = $this->db->table('reviews r')
            ->select('r.*, o.order_code, oi.product_name, oi.product_slug, u.name AS customer_name, u.email AS customer_email')
            ->join('orders o', 'o.id = r.order_id', 'inner')
            ->join('order_items oi', 'oi.id = r.order_item_id', 'inner')
            ->join('users u', 'u.id = r.user_id', 'inner');

        if ($visibility === 'visible') {
            $builder->where('r.is_hidden', 0);
        } elseif ($visibility === 'hidden') {
            $builder->where('r.is_hidden', 1);
        }

        if ($rating !== null) {
            $builder->where('r.rating', $rating);
        }
        if ($productId !== null) {
            $builder->where('r.product_id', $productId);
        }

        if ($parsed['q'] !== '') {
            $esc     = $this->db->likeEscapeChar;
            $escaped = str_replace([$esc, '%', '_'], [$esc . $esc, $esc . '%', $esc . '_'], $parsed['q']);
            $builder->groupStart()
                ->like('r.comment', $escaped, 'both', null, true)
                ->orLike('oi.product_name', $escaped, 'both', null, true)
                ->orLike('o.order_code', $escaped, 'both', null, true)
                ->orLike('u.name', $escaped, 'both', null, true)
                ->orLike('u.email', $escaped, 'both', null, true)
                ->groupEnd();
        }

        $total = $builder->countAllResults(false);
        $rows  = $builder->orderBy('r.created_at', 'DESC')
            ->orderBy('r.id', 'DESC')
            ->limit($parsed['per_page'], ($parsed['page'] - 1) * $parsed['per_page'])
            ->get()
            ->getResultArray();

        $reviewIds = array_map(static fn (array $r): int => (int) $r['id'], $rows);
        $imgMap    = self::fetchReviewImagesMap($this->db, $reviewIds);

        return [
            'items' => array_map(
                static fn (array $row): array => ReviewDto::forAdmin($row, $imgMap[(int) $row['id']] ?? []),
                $rows,
            ),
            'page'     => $parsed['page'],
            'per_page' => $parsed['per_page'],
            'total'    => $total,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function moderateVisibility(
        int $ownerUserId,
        int $reviewId,
        bool $isHidden,
        mixed $rawReason,
    ): array {
        if ($reviewId <= 0) {
            throw new ApiDomainException('REVIEW_NOT_FOUND', 'Ulasan tidak ditemukan.', 404);
        }

        $hiddenReason = null;
        if ($isHidden) {
            $hiddenReason = $this->sanitizeHiddenReason($rawReason);
        }

        $nowSql = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->format('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();
        $txActive = true;

        try {
            $lockedReview = $this->db->query(
                'SELECT * FROM reviews WHERE id = ? FOR UPDATE',
                [$reviewId],
            )->getRowArray();

            if (! is_array($lockedReview)) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('REVIEW_NOT_FOUND', 'Ulasan tidak ditemukan.', 404);
            }

            $productId = (int) $lockedReview['product_id'];
            $this->db->query('SELECT id FROM products WHERE id = ? FOR UPDATE', [$productId])->getRowArray();

            $updateData = [
                'is_hidden'     => $isHidden ? 1 : 0,
                'hidden_reason' => $isHidden ? $hiddenReason : null,
                'hidden_by'     => $isHidden ? $ownerUserId : null,
                'hidden_at'     => $isHidden ? $nowSql : null,
                'updated_at'    => $nowSql,
            ];

            $this->db->table('reviews')->where('id', $reviewId)->update($updateData);

            $this->recalculateProductRatingLocked($productId, $nowSql);

            if ($this->db->transStatus() === false) {
                $txActive = false;
                $this->db->transRollback();

                throw new ApiDomainException('REVIEW_MODERATION_FAILED', 'Gagal memperbarui status visibilitas ulasan.', 500);
            }

            $txActive = false;
            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            throw $e;
        } catch (Throwable $e) {
            if ($txActive) {
                $this->db->transRollback();
            }
            log_message('error', "ReviewService::moderateVisibility failed reviewId={$reviewId}: {$e->getMessage()}");

            throw new ApiDomainException('REVIEW_MODERATION_FAILED', 'Gagal memperbarui status visibilitas ulasan.', 500);
        }

        $row = $this->db->table('reviews r')
            ->select('r.*, o.order_code, oi.product_name, oi.product_slug, u.name AS customer_name, u.email AS customer_email')
            ->join('orders o', 'o.id = r.order_id', 'inner')
            ->join('order_items oi', 'oi.id = r.order_item_id', 'inner')
            ->join('users u', 'u.id = r.user_id', 'inner')
            ->where('r.id', $reviewId)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException('REVIEW_MODERATION_FAILED', 'Ulasan tidak ditemukan setelah diperbarui.', 500);
        }

        $imgMap = self::fetchReviewImagesMap($this->db, [$reviewId]);

        return ReviewDto::forAdmin($row, $imgMap[$reviewId] ?? []);
    }

    /**
     * @param BaseConnection<object, object> $db
     * @param list<int>                      $reviewIds
     *
     * @return array<int, list<array<string, mixed>>>
     */
    public static function fetchReviewImagesMap(BaseConnection $db, array $reviewIds): array
    {
        $ids = array_values(array_unique(array_filter($reviewIds, static fn (int $id): bool => $id > 0)));
        if ($ids === []) {
            return [];
        }

        $rows = $db->table('review_images')
            ->whereIn('review_id', $ids)
            ->orderBy('review_id', 'ASC')
            ->orderBy('sort_order', 'ASC')
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $map = [];
        foreach ($rows as $img) {
            $rid         = (int) $img['review_id'];
            $map[$rid][] = $img;
        }

        return $map;
    }

    private function assertEligibleOrderItemPreCheck(int $userId, int $orderId, int $orderItemId): void
    {
        $order = $this->db->table('orders')
            ->select('id, user_id, status')
            ->where('id', $orderId)
            ->get()
            ->getRowArray();

        if (! is_array($order) || (int) $order['user_id'] !== $userId) {
            throw new ApiDomainException('ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        if ((string) $order['status'] !== 'completed') {
            throw new ApiDomainException(
                'ORDER_NOT_COMPLETED',
                'Ulasan hanya dapat dikirim untuk pesanan yang sudah berstatus Selesai.',
                409,
            );
        }

        $orderItem = $this->db->table('order_items')
            ->select('id')
            ->where('id', $orderItemId)
            ->where('order_id', $orderId)
            ->get()
            ->getRowArray();

        if (! is_array($orderItem)) {
            throw new ApiDomainException('ORDER_ITEM_NOT_FOUND', 'Item pesanan tidak ditemukan.', 404);
        }

        $existing = $this->db->table('reviews')
            ->select('id')
            ->where('order_item_id', $orderItemId)
            ->get()
            ->getRowArray();

        if (is_array($existing)) {
            throw new ApiDomainException(
                'REVIEW_ALREADY_EXISTS',
                'Item pesanan ini sudah pernah Anda ulas sebelumnya.',
                409,
            );
        }
    }

    private function storeReviewPhotoOrThrow(UploadedFile $file): string
    {
        $errCode = $file->getError();
        if ($errCode === UPLOAD_ERR_INI_SIZE || $errCode === UPLOAD_ERR_FORM_SIZE) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Ukuran foto testimoni melebihi batas maksimal 2 MB.',
                422,
                ['images' => 'Ukuran setiap foto testimoni maksimal 2 MB.'],
            );
        }

        try {
            return $this->storage->store($file);
        } catch (ApiDomainException $e) {
            $errors = $e->getErrors();
            if ($errors !== null && isset($errors['image'])) {
                $errors['images'] = $errors['image'];
                unset($errors['image']);
            }
            throw new ApiDomainException(
                $e->getErrorCode(),
                $e->getMessage(),
                $e->getStatusCode(),
                $errors,
            );
        }
    }

    private function recalculateProductRatingLocked(int $productId, string $nowSql): void
    {
        $agg = $this->db->query(
            'SELECT COUNT(*) AS cnt, COALESCE(ROUND(AVG(rating), 2), 0.00) AS avg_rating
             FROM reviews
             WHERE product_id = ? AND is_hidden = 0',
            [$productId],
        )->getRowArray();

        $reviewCount = (int) ($agg['cnt'] ?? 0);
        $ratingAvg   = number_format((float) ($agg['avg_rating'] ?? 0), 2, '.', '');

        $this->db->table('products')
            ->where('id', $productId)
            ->update([
                'rating_avg'   => $reviewCount > 0 ? $ratingAvg : '0.00',
                'review_count' => $reviewCount,
                'updated_at'   => $nowSql,
            ]);
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseRating(mixed $rawRating, bool $allowString, array &$errors): int
    {
        if (is_int($rawRating)) {
            $val = $rawRating;
        } elseif ($allowString && is_string($rawRating) && preg_match('/^[1-5]$/', trim($rawRating)) === 1) {
            $val = (int) trim($rawRating);
        } else {
            $errors['rating'] = 'Rating wajib berupa bilangan bulat antara 1 sampai 5.';

            return 0;
        }

        if ($val < 1 || $val > 5) {
            $errors['rating'] = 'Rating harus berada di antara 1 sampai 5 bintang.';

            return 0;
        }

        return $val;
    }

    /**
     * @param array<string, string> $errors
     */
    private function sanitizeComment(mixed $rawComment, array &$errors): ?string
    {
        if ($rawComment === null) {
            return null;
        }
        if (! is_string($rawComment)) {
            $errors['comment'] = 'Komentar ulasan harus berupa teks.';

            return null;
        }

        $utf8Safe = mb_scrub($rawComment, 'UTF-8');
        $stripped = preg_replace('/<\/?[a-zA-Z!\/?][^>]*>/u', '', $utf8Safe) ?? $utf8Safe;
        $clean    = preg_replace('/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/u', '', $stripped) ?? '';
        $clean    = str_replace(["\r\n", "\r"], "\n", $clean);
        $clean    = trim($clean);

        if ($clean === '') {
            return null;
        }

        if (mb_strlen($clean, 'UTF-8') > self::MAX_COMMENT_LENGTH) {
            $errors['comment'] = 'Komentar ulasan maksimal 1000 karakter.';

            return null;
        }

        return $clean;
    }

    private function sanitizeHiddenReason(mixed $rawReason): string
    {
        if (! is_string($rawReason)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Alasan moderasi ulasan wajib berupa teks 5 sampai 255 karakter.',
                422,
                ['hidden_reason' => 'Alasan moderasi wajib diisi minimal 5 karakter.'],
            );
        }

        $utf8Safe = mb_scrub($rawReason, 'UTF-8');
        $stripped = preg_replace('/<\/?[a-zA-Z!\/?][^>]*>/u', '', $utf8Safe) ?? $utf8Safe;
        $clean    = preg_replace('/[\x00-\x1F\x7F]+/u', ' ', $stripped) ?? '';
        $clean    = preg_replace('/\s+/u', ' ', trim($clean)) ?? '';
        $len      = mb_strlen($clean, 'UTF-8');

        if ($len < 5 || $len > 255) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Alasan moderasi ulasan wajib antara 5 sampai 255 karakter.',
                422,
                ['hidden_reason' => 'Alasan moderasi wajib antara 5 sampai 255 karakter.'],
            );
        }

        return $clean;
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseOptionalRatingFilter(mixed $raw, array &$errors): ?int
    {
        if ($raw === null || $raw === '') {
            return null;
        }
        $str = is_int($raw) ? (string) $raw : (is_string($raw) ? trim($raw) : '');
        if (preg_match('/^[1-5]$/', $str) !== 1) {
            $errors['rating'] = 'Parameter rating harus antara 1 sampai 5.';

            return null;
        }

        return (int) $str;
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseOptionalBoolQuery(mixed $raw, string $field, array &$errors): ?bool
    {
        if ($raw === null || $raw === '') {
            return null;
        }
        $str = is_bool($raw) ? ($raw ? '1' : '0') : (is_string($raw) ? strtolower(trim($raw)) : (is_int($raw) ? (string) $raw : ''));
        if (in_array($str, ['1', 'true'], true)) {
            return true;
        }
        if (in_array($str, ['0', 'false'], true)) {
            return false;
        }
        $errors[$field] = "Parameter {$field} harus berupa boolean (1/0 atau true/false).";

        return null;
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseVisibilityFilter(mixed $raw, array &$errors): string
    {
        if ($raw === null || $raw === '') {
            return 'all';
        }
        if (! is_string($raw)) {
            $errors['visibility'] = 'Parameter visibility harus berupa teks.';

            return 'all';
        }
        $normalized = strtolower(trim($raw));
        if (! in_array($normalized, ['all', 'visible', 'hidden'], true)) {
            $errors['visibility'] = 'Parameter visibility harus salah satu dari: all, visible, hidden.';

            return 'all';
        }

        return $normalized;
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseOptionalPositiveInt(mixed $raw, string $field, array &$errors): ?int
    {
        if ($raw === null || $raw === '') {
            return null;
        }
        $str = is_int($raw) ? (string) $raw : (is_string($raw) ? trim($raw) : '');
        if (preg_match('/^[1-9]\d*$/', $str) !== 1) {
            $errors[$field] = "Parameter {$field} harus berupa bilangan bulat positif.";

            return null;
        }

        return (int) $str;
    }
}
