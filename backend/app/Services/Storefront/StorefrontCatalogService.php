<?php

declare(strict_types=1);

namespace App\Services\Storefront;

use App\DTO\ReviewDto;
use App\Exceptions\ApiDomainException;
use App\Services\Review\ReviewService;
use CodeIgniter\Database\BaseConnection;
use Config\Database;

final class StorefrontCatalogService
{
    private BaseConnection $db;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db = $db ?? Database::connect();
    }

    /**
     * @return list<array<string, mixed>>
     */
    public function listActiveCategories(): array
    {
        $rows = $this->db->query(
            'SELECT c.id, c.name, c.slug, c.description,
                    COUNT(p.id) AS product_count
             FROM categories c
             LEFT JOIN products p
               ON p.category_id = c.id
              AND p.deleted_at IS NULL
              AND p.is_active = 1
             WHERE c.is_active = 1
             GROUP BY c.id, c.name, c.slug, c.description
             ORDER BY c.name ASC',
        )->getResultArray();

        return array_map(
            static fn (array $r): array => [
                'id'            => (int) $r['id'],
                'name'          => (string) $r['name'],
                'slug'          => (string) $r['slug'],
                'description'   => $r['description'] !== null ? (string) $r['description'] : null,
                'product_count' => (int) $r['product_count'],
            ],
            $rows,
        );
    }

    /**
     * @return array<string, mixed>
     */
    public function getHighlights(?int $customerUserId = null): array
    {
        $categories = $this->listActiveCategories();

        $popularRows = $this->db->query(
            'SELECT p.*, c.name AS category_name, COUNT(f.id) AS favorite_count
             FROM products p
             INNER JOIN categories c ON c.id = p.category_id AND c.is_active = 1
             LEFT JOIN favorites f ON f.product_id = p.id
             WHERE p.deleted_at IS NULL AND p.is_active = 1
             GROUP BY p.id, c.name
             ORDER BY favorite_count DESC, p.id DESC
             LIMIT 6',
        )->getResultArray();

        $latestRows = $this->db->query(
            'SELECT p.*, c.name AS category_name
             FROM products p
             INNER JOIN categories c ON c.id = p.category_id AND c.is_active = 1
             WHERE p.deleted_at IS NULL AND p.is_active = 1
             ORDER BY p.created_at DESC, p.id DESC
             LIMIT 6',
        )->getResultArray();

        $complementaryRows = $this->db->query(
            'SELECT p.*, c.name AS category_name
             FROM products p
             INNER JOIN categories c ON c.id = p.category_id AND c.is_active = 1
             WHERE p.deleted_at IS NULL AND p.is_active = 1
               AND p.butuh_kemasan_protektif = 0
             ORDER BY CASE WHEN p.stock > 0 THEN 0 ELSE 1 END ASC, p.id DESC
             LIMIT 6',
        )->getResultArray();

        if ($complementaryRows === []) {
            $complementaryRows = $latestRows;
            usort(
                $complementaryRows,
                static fn (array $a, array $b): int => ((int) $b['stock'] > 0 ? 1 : 0) <=> ((int) $a['stock'] > 0 ? 1 : 0),
            );
            $complementaryRows = array_slice($complementaryRows, 0, 4);
        }

        $mediumRows = $this->db->query(
            "SELECT DISTINCT p.growing_medium
             FROM products p
             INNER JOIN categories c ON c.id = p.category_id AND c.is_active = 1
             WHERE p.deleted_at IS NULL AND p.is_active = 1
               AND p.growing_medium IS NOT NULL AND TRIM(p.growing_medium) <> ''
             ORDER BY p.growing_medium ASC
             LIMIT 20",
        )->getResultArray();

        $growingMediumOptions = array_values(array_map(
            static fn (array $r): string => trim((string) $r['growing_medium']),
            $mediumRows,
        ));

        $keywords = [];
        foreach ($categories as $cat) {
            if (count($keywords) < 6) {
                $keywords[] = (string) $cat['name'];
            }
        }
        foreach ($popularRows as $pr) {
            $name = (string) $pr['name'];
            if (count($keywords) < 6 && ! in_array($name, $keywords, true)) {
                $keywords[] = $name;
            }
        }

        $allRows   = array_merge($popularRows, $latestRows, $complementaryRows);
        $imagesMap = $this->fetchImagesMap($allRows);
        $favSet    = $this->fetchFavoritedSet($allRows, $customerUserId);

        return [
            'categories'             => $categories,
            'popular_products'       => $this->formatProductList($popularRows, $imagesMap, $favSet),
            'latest_products'        => $this->formatProductList($latestRows, $imagesMap, $favSet),
            'complementary_products' => $this->formatProductList($complementaryRows, $imagesMap, $favSet),
            'popular_keywords'       => $keywords,
            'growing_medium_options' => $growingMediumOptions,
        ];
    }

    /**
     * @param array<string, mixed> $filters
     *
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listProducts(array $filters, ?int $customerUserId = null): array
    {
        $page    = max(1, min(100000, (int) ($filters['page'] ?? 1)));
        $perPage = max(1, min(50, (int) ($filters['per_page'] ?? 20)));
        $search  = mb_substr(trim((string) ($filters['search'] ?? '')), 0, 120);
        $sort    = strtolower(trim((string) ($filters['sort'] ?? 'latest')));

        $errors = [];
        if (! in_array($sort, ['latest', 'popular', 'price_asc', 'price_desc'], true)) {
            $errors['sort'] = 'Sort harus salah satu dari: latest, popular, price_asc, price_desc.';
        }

        $categoryId = $this->parseOptionalPositiveInt($filters['category_id'] ?? null, 'category_id', $errors);
        $minPrice   = $this->parseOptionalNonNegativeInt($filters['min_price'] ?? null, 'min_price', $errors);
        $maxPrice   = $this->parseOptionalNonNegativeInt($filters['max_price'] ?? null, 'max_price', $errors);

        if ($minPrice !== null && $maxPrice !== null && $minPrice > $maxPrice) {
            $errors['min_price'] = 'Harga minimum tidak boleh melebihi harga maksimum.';
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter filter produk tidak valid.', 422, $errors);
        }

        $growingMedium = trim((string) ($filters['growing_medium'] ?? ''));

        $builder = $this->db->table('products p')
            ->select('p.*, c.name AS category_name')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1);

        if ($categoryId !== null) {
            $builder->where('p.category_id', $categoryId);
        }
        if ($growingMedium !== '') {
            $builder->where('p.growing_medium', $growingMedium);
        }
        if ($minPrice !== null) {
            $builder->where('p.price >=', $minPrice);
        }
        if ($maxPrice !== null) {
            $builder->where('p.price <=', $maxPrice);
        }
        if ($search !== '') {
            $esc     = $this->db->likeEscapeChar;
            $escaped = str_replace([$esc, '%', '_'], [$esc . $esc, $esc . '%', $esc . '_'], $search);
            $builder->groupStart()
                ->like('p.name', $escaped, 'both', null, true)
                ->orLike('p.description', $escaped, 'both', null, true)
                ->orLike('p.growing_medium', $escaped, 'both', null, true)
                ->orLike('c.name', $escaped, 'both', null, true)
                ->groupEnd();
        }

        $total = $builder->countAllResults(false);

        if ($sort === 'popular') {
            $builder->select('(SELECT COUNT(*) FROM favorites f WHERE f.product_id = p.id) AS fav_cnt', false)
                ->orderBy('fav_cnt', 'DESC', false)
                ->orderBy('p.id', 'DESC');
        } elseif ($sort === 'price_asc') {
            $builder->orderBy('p.price', 'ASC')->orderBy('p.id', 'DESC');
        } elseif ($sort === 'price_desc') {
            $builder->orderBy('p.price', 'DESC')->orderBy('p.id', 'DESC');
        } else {
            $builder->orderBy('p.created_at', 'DESC')->orderBy('p.id', 'DESC');
        }

        $rows      = $builder->limit($perPage, ($page - 1) * $perPage)->get()->getResultArray();
        $imagesMap = $this->fetchImagesMap($rows);
        $favSet    = $this->fetchFavoritedSet($rows, $customerUserId);

        return [
            'items'    => $this->formatProductList($rows, $imagesMap, $favSet),
            'page'     => $page,
            'per_page' => $perPage,
            'total'    => $total,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function getProductDetail(string $idOrSlug, ?int $customerUserId = null): array
    {
        $trimmed = trim($idOrSlug);
        if ($trimmed === '') {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $builder = $this->db->table('products p')
            ->select('p.*, c.name AS category_name')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1);

        if (preg_match('/^\d+$/', $trimmed) === 1) {
            $id = filter_var($trimmed, FILTER_VALIDATE_INT);
            if ($id === false || $id <= 0) {
                throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
            }
            $builder->where('p.id', $id);
        } else {
            $builder->where('p.slug', $trimmed);
        }

        $row = $builder->get()->getRowArray();
        if (! is_array($row)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $productId        = (int) $row['id'];
        $categoryId       = (int) $row['category_id'];
        $needsProtective  = ((int) ($row['butuh_kemasan_protektif'] ?? 0) === 1) ? 1 : 0;

        $relatedRows = $this->db->query(
            'SELECT p.*, c.name AS category_name
             FROM products p
             INNER JOIN categories c ON c.id = p.category_id AND c.is_active = 1
             WHERE p.deleted_at IS NULL AND p.is_active = 1 AND p.id <> ?
             ORDER BY
               CASE WHEN p.stock > 0 THEN 0 ELSE 1 END ASC,
               CASE
                 WHEN ? = 1 THEN CASE WHEN p.butuh_kemasan_protektif = 0 THEN 0 WHEN p.category_id = ? THEN 1 ELSE 2 END
                 ELSE CASE WHEN p.category_id = ? THEN 0 WHEN p.butuh_kemasan_protektif = 0 THEN 1 ELSE 2 END
               END ASC,
               p.id DESC
             LIMIT 4',
            [$productId, $needsProtective, $categoryId, $categoryId],
        )->getResultArray();

        $favCountRow = $this->db->query(
            'SELECT COUNT(*) AS cnt FROM favorites WHERE product_id = ?',
            [$productId],
        )->getRowArray();

        $allRows   = array_merge([$row], $relatedRows);
        $imagesMap = $this->fetchImagesMap($allRows);
        $favSet    = $this->fetchFavoritedSet($allRows, $customerUserId);

        $formatted                     = $this->formatProduct($row, $imagesMap[$productId] ?? [], isset($favSet[$productId]));
        $formatted['favorite_count']   = (int) ($favCountRow['cnt'] ?? 0);
        $formatted['rating_breakdown'] = $this->fetchRatingBreakdown($productId);
        $formatted['recent_reviews']   = $this->fetchRecentVisibleReviews($productId);
        $formatted['related_products'] = $this->formatProductList($relatedRows, $imagesMap, $favSet);

        return $formatted;
    }

    /**
     * @param list<array<string, mixed>> $rows
     *
     * @return array<int, list<array<string, mixed>>>
     */
    public function fetchImagesMap(array $rows): array
    {
        $ids = array_values(array_unique(array_map(static fn (array $r): int => (int) $r['id'], $rows)));
        if ($ids === []) {
            return [];
        }

        $imageRows = $this->db->table('product_images')
            ->whereIn('product_id', $ids)
            ->orderBy('is_primary', 'DESC')
            ->orderBy('sort_order', 'ASC')
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $map = [];
        foreach ($imageRows as $img) {
            $pid         = (int) $img['product_id'];
            $map[$pid][] = [
                'id'         => (int) $img['id'],
                'product_id' => $pid,
                'image_url'  => (string) $img['image_url'],
                'is_primary' => (int) $img['is_primary'] === 1,
                'sort_order' => (int) $img['sort_order'],
            ];
        }

        return $map;
    }

    /**
     * @param list<array<string, mixed>> $rows
     *
     * @return array<int, bool>
     */
    private function fetchFavoritedSet(array $rows, ?int $customerUserId): array
    {
        if ($customerUserId === null || $rows === []) {
            return [];
        }

        $ids = array_values(array_unique(array_map(static fn (array $r): int => (int) $r['id'], $rows)));
        $favRows = $this->db->table('favorites')
            ->select('product_id')
            ->where('user_id', $customerUserId)
            ->whereIn('product_id', $ids)
            ->get()
            ->getResultArray();

        $set = [];
        foreach ($favRows as $f) {
            $set[(int) $f['product_id']] = true;
        }

        return $set;
    }

    /**
     * @param list<array<string, mixed>>             $rows
     * @param array<int, list<array<string, mixed>>> $imagesMap
     * @param array<int, bool>                       $favSet
     *
     * @return list<array<string, mixed>>
     */
    private function formatProductList(array $rows, array $imagesMap, array $favSet): array
    {
        return array_map(
            fn (array $row): array => $this->formatProduct(
                $row,
                $imagesMap[(int) $row['id']] ?? [],
                isset($favSet[(int) $row['id']]),
            ),
            $rows,
        );
    }

    /**
     * @param array<string, mixed>       $row
     * @param list<array<string, mixed>> $images
     *
     * @return array<string, mixed>
     */
    public function formatProduct(array $row, array $images, bool $isFavorited): array
    {
        $primaryUrl = $images !== [] ? (string) $images[0]['image_url'] : null;

        return [
            'id'                      => (int) $row['id'],
            'category_id'             => (int) $row['category_id'],
            'category_name'           => $row['category_name'] !== null ? (string) $row['category_name'] : null,
            'name'                    => (string) $row['name'],
            'slug'                    => (string) $row['slug'],
            'description'             => (string) $row['description'],
            'price'                   => (int) $row['price'],
            'stock'                   => (int) $row['stock'],
            'weight_grams'            => (int) $row['weight_grams'],
            'pot_size'                => $row['pot_size'] !== null ? (string) $row['pot_size'] : null,
            'leaf_condition'          => $row['leaf_condition'] !== null ? (string) $row['leaf_condition'] : null,
            'growing_medium'          => $row['growing_medium'] !== null ? (string) $row['growing_medium'] : null,
            'care_tips'               => $row['care_tips'] !== null ? (string) $row['care_tips'] : null,
            'butuh_kemasan_protektif' => (int) $row['butuh_kemasan_protektif'] === 1,
            'rating_avg'              => round((float) ($row['rating_avg'] ?? 0), 2),
            'review_count'            => (int) ($row['review_count'] ?? 0),
            'primary_image_url'       => $primaryUrl,
            'images'                  => $images,
            'is_favorited'            => $isFavorited,
        ];
    }

    /**
     * @return array<string, int>
     */
    private function fetchRatingBreakdown(int $productId): array
    {
        $breakdown = ['5' => 0, '4' => 0, '3' => 0, '2' => 0, '1' => 0];
        $rows      = $this->db->query(
            'SELECT rating, COUNT(*) AS cnt
             FROM reviews
             WHERE product_id = ? AND is_hidden = 0
             GROUP BY rating',
            [$productId],
        )->getResultArray();

        foreach ($rows as $r) {
            $star = (string) ((int) $r['rating']);
            if (array_key_exists($star, $breakdown)) {
                $breakdown[$star] = (int) $r['cnt'];
            }
        }

        return $breakdown;
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function fetchRecentVisibleReviews(int $productId): array
    {
        $rows = $this->db->table('reviews r')
            ->select('r.*, u.name AS reviewer_name')
            ->join('users u', 'u.id = r.user_id', 'inner')
            ->where('r.product_id', $productId)
            ->where('r.is_hidden', 0)
            ->orderBy('r.created_at', 'DESC')
            ->orderBy('r.id', 'DESC')
            ->limit(3)
            ->get()
            ->getResultArray();

        if ($rows === []) {
            return [];
        }

        $reviewIds = array_map(static fn (array $r): int => (int) $r['id'], $rows);
        $imgMap    = ReviewService::fetchReviewImagesMap($this->db, $reviewIds);

        return array_map(
            static fn (array $r): array => ReviewDto::forPublic($r, $imgMap[(int) $r['id']] ?? []),
            $rows,
        );
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseOptionalPositiveInt(mixed $raw, string $field, array &$errors): ?int
    {
        if ($raw === null || $raw === '') {
            return null;
        }
        $str = trim((string) $raw);
        if (preg_match('/^\d+$/', $str) !== 1 || (int) $str < 1) {
            $errors[$field] = "Parameter {$field} harus berupa bilangan bulat positif.";

            return null;
        }

        return (int) $str;
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseOptionalNonNegativeInt(mixed $raw, string $field, array &$errors): ?int
    {
        if ($raw === null || $raw === '') {
            return null;
        }
        $str = trim((string) $raw);
        if (preg_match('/^\d+$/', $str) !== 1) {
            $errors[$field] = "Parameter {$field} harus berupa bilangan bulat non-negatif.";

            return null;
        }

        return (int) $str;
    }
}
