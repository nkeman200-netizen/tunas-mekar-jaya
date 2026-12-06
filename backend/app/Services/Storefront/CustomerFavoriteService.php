<?php

declare(strict_types=1);

namespace App\Services\Storefront;

use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use Config\Database;

final class CustomerFavoriteService
{
    private BaseConnection $db;
    private StorefrontCatalogService $catalogService;

    public function __construct(?BaseConnection $db = null, ?StorefrontCatalogService $catalogService = null)
    {
        $this->db             = $db ?? Database::connect();
        $this->catalogService = $catalogService ?? new StorefrontCatalogService($this->db);
    }

    /**
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listFavorites(int $userId, int $page = 1, int $perPage = 20): array
    {
        $safePage    = max(1, min(100000, $page));
        $safePerPage = max(1, min(50, $perPage));

        $builder = $this->db->table('favorites f')
            ->select('p.*, c.name AS category_name')
            ->join('products p', 'p.id = f.product_id', 'inner')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('f.user_id', $userId)
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1);

        $total = $builder->countAllResults(false);
        $rows  = $builder
            ->orderBy('f.created_at', 'DESC')
            ->orderBy('f.id', 'DESC')
            ->limit($safePerPage, ($safePage - 1) * $safePerPage)
            ->get()
            ->getResultArray();

        $imagesMap = $this->catalogService->fetchImagesMap($rows);
        $items     = array_map(
            fn (array $r): array => $this->catalogService->formatProduct(
                $r,
                $imagesMap[(int) $r['id']] ?? [],
                true,
            ),
            $rows,
        );

        return [
            'items'    => $items,
            'page'     => $safePage,
            'per_page' => $safePerPage,
            'total'    => $total,
        ];
    }

    /**
     * @return array{product_id: int, is_favorited: bool, created: bool}
     */
    public function addFavorite(int $userId, int $productId): array
    {
        if ($productId <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $product = $this->db->table('products p')
            ->select('p.id')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('p.id', $productId)
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1)
            ->get()
            ->getRowArray();

        if (! is_array($product)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan atau tidak tersedia.', 404);
        }

        $existing = $this->db->table('favorites')
            ->select('id')
            ->where('user_id', $userId)
            ->where('product_id', $productId)
            ->get()
            ->getRowArray();

        if (is_array($existing)) {
            return [
                'product_id'   => $productId,
                'is_favorited' => true,
                'created'      => false,
            ];
        }

        try {
            $this->db->table('favorites')->insert([
                'user_id'    => $userId,
                'product_id' => $productId,
                'created_at' => date('Y-m-d H:i:s'),
            ]);

            return [
                'product_id'   => $productId,
                'is_favorited' => true,
                'created'      => true,
            ];
        } catch (DatabaseException $e) {
            if ($e->getCode() === 1062 || str_contains($e->getMessage(), '1062')) {
                return [
                    'product_id'   => $productId,
                    'is_favorited' => true,
                    'created'      => false,
                ];
            }

            throw $e;
        }
    }

    /**
     * @return array{product_id: int, is_favorited: bool}
     */
    public function removeFavorite(int $userId, int $productId): array
    {
        if ($productId <= 0) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        $this->db->table('favorites')
            ->where('user_id', $userId)
            ->where('product_id', $productId)
            ->delete();

        return [
            'product_id'   => $productId,
            'is_favorited' => false,
        ];
    }
}
