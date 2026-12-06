<?php

declare(strict_types=1);

namespace App\Services\Catalog;

use App\DTO\CategoryDto;
use App\DTO\ProductDto;
use App\DTO\ProductImageDto;
use App\Exceptions\ApiDomainException;
use App\Models\CategoryModel;
use App\Models\ProductImageModel;
use App\Models\ProductModel;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\BaseBuilder;
use CodeIgniter\Database\Exceptions\DatabaseException;
use Config\Database;

final class AdminProductService
{
    public const LOW_STOCK_THRESHOLD = 5;

    private readonly BaseConnection $db;
    private readonly ProductModel $products;
    private readonly CategoryModel $categories;
    private readonly ProductImageModel $images;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db         = $db ?? Database::connect();
        $this->products   = new ProductModel($this->db);
        $this->categories = new CategoryModel($this->db);
        $this->images     = new ProductImageModel($this->db);
    }

    /**
     * Mengembalikan daftar produk berpaginasi dalam tepat 3 query konstan (COUNT, products LEFT JOIN categories, batch images).
     *
     * @param array{
     *     page: int,
     *     per_page: int,
     *     search: ?string,
     *     category_id: ?int,
     *     status: string,
     *     low_stock: bool
     * } $filters
     *
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listPaginated(array $filters): array
    {
        $page    = max(1, $filters['page']);
        $perPage = min(50, max(1, $filters['per_page']));
        $offset  = ($page - 1) * $perPage;

        $countBuilder = $this->db->table('products p');
        $this->applyFilters($countBuilder, $filters);
        $total = (int) $countBuilder->countAllResults();

        if ($total === 0) {
            return [
                'items'    => [],
                'page'     => $page,
                'per_page' => $perPage,
                'total'    => 0,
            ];
        }

        $listBuilder = $this->db->table('products p')
            ->select(
                'p.*, c.name AS category_name, c.slug AS category_slug',
            )
            ->join('categories c', 'c.id = p.category_id', 'left');
        $this->applyFilters($listBuilder, $filters);

        $rows = $listBuilder
            ->orderBy('p.updated_at', 'DESC')
            ->orderBy('p.id', 'DESC')
            ->limit($perPage, $offset)
            ->get()
            ->getResultArray();

        $productIds = array_map(static fn (array $r): int => (int) $r['id'], $rows);
        $imagesByProduct = $this->loadImagesByProductIds($productIds);

        $items = [];
        foreach ($rows as $row) {
            $pid = (int) $row['id'];
            $cat = isset($row['category_name']) ? [
                'id'   => (int) $row['category_id'],
                'name' => (string) $row['category_name'],
                'slug' => (string) ($row['category_slug'] ?? ''),
            ] : null;

            $items[] = ProductDto::fromRow($row, $cat, $imagesByProduct[$pid] ?? []);
        }

        return [
            'items'    => $items,
            'page'     => $page,
            'per_page' => $perPage,
            'total'    => $total,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function getById(int $id): array
    {
        $row = $this->products->withDeleted()->find($id);
        if (! is_array($row)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        return $this->hydrateSingleProduct($row);
    }

    /**
     * @param array<string, mixed> $input
     *
     * @return array<string, mixed>
     */
    public function create(array $input): array
    {
        $category = $this->categories->find((int) $input['category_id']);
        if (! is_array($category)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Validasi input gagal.',
                422,
                ['category_id' => 'Kategori yang dipilih tidak ditemukan.'],
            );
        }

        $maxAttempts = 5;
        $insertedId  = null;

        for ($attempt = 1; $attempt <= $maxAttempts; $attempt++) {
            $slug = CatalogSlugGenerator::generateUnique(
                (string) $input['name'],
                'produk',
                180,
                fn (string $candidate): bool => $this->products->withDeleted()->where('slug', $candidate)->countAllResults() > 0,
            );

            try {
                $id = $this->products->insert([
                    'category_id'             => (int) $input['category_id'],
                    'name'                    => (string) $input['name'],
                    'slug'                    => $slug,
                    'description'             => (string) $input['description'],
                    'price'                   => (int) $input['price'],
                    'stock'                   => (int) $input['stock'],
                    'weight_grams'            => (int) $input['weight_grams'],
                    'pot_size'                => $input['pot_size'],
                    'leaf_condition'          => $input['leaf_condition'],
                    'growing_medium'          => $input['growing_medium'],
                    'care_tips'               => $input['care_tips'],
                    'butuh_kemasan_protektif' => $input['butuh_kemasan_protektif'] ? 1 : 0,
                    'is_active'               => $input['is_active'] ? 1 : 0,
                ], true);

                if ($id !== false) {
                    $insertedId = (int) $id;
                    break;
                }

                $dbError = $this->db->error();
                if (((int) ($dbError['code'] ?? 0)) === 1062 && $attempt < $maxAttempts) {
                    continue;
                }
                if (((int) ($dbError['code'] ?? 0)) === 1452) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Validasi input gagal.',
                        422,
                        ['category_id' => 'Kategori yang dipilih tidak ditemukan.'],
                    );
                }
                break;
            } catch (DatabaseException $e) {
                if ($this->isDuplicateEntryException($e) && $attempt < $maxAttempts) {
                    continue;
                }
                if ($this->isForeignKeyNotFoundException($e)) {
                    throw new ApiDomainException(
                        'VALIDATION_ERROR',
                        'Validasi input gagal.',
                        422,
                        ['category_id' => 'Kategori yang dipilih tidak ditemukan.'],
                    );
                }

                throw $e;
            }
        }

        if ($insertedId === null) {
            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menyimpan produk.', 500);
        }

        return $this->getById($insertedId);
    }

    /**
     * @param array<string, mixed> $input
     *
     * @return array<string, mixed>
     */
    public function update(int $id, array $input): array
    {
        $category = $this->categories->find((int) $input['category_id']);
        if (! is_array($category)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Validasi input gagal.',
                422,
                ['category_id' => 'Kategori yang dipilih tidak ditemukan.'],
            );
        }

        $this->db->transBegin();

        try {
            $locked = $this->lockProductOrFail($id);
            if ($locked['deleted_at'] !== null) {
                throw new ApiDomainException(
                    'PRODUCT_ARCHIVED',
                    'Produk yang diarsipkan tidak dapat diubah. Pulihkan arsip terlebih dahulu.',
                    409,
                );
            }

            $now = date('Y-m-d H:i:s');
            $this->db->table('products')->where('id', $id)->update([
                'category_id'             => (int) $input['category_id'],
                'name'                    => (string) $input['name'],
                'description'             => (string) $input['description'],
                'price'                   => (int) $input['price'],
                'stock'                   => (int) $input['stock'],
                'weight_grams'            => (int) $input['weight_grams'],
                'pot_size'                => $input['pot_size'],
                'leaf_condition'          => $input['leaf_condition'],
                'growing_medium'          => $input['growing_medium'],
                'care_tips'               => $input['care_tips'],
                'butuh_kemasan_protektif' => $input['butuh_kemasan_protektif'] ? 1 : 0,
                'is_active'               => $input['is_active'] ? 1 : 0,
                'updated_at'              => $now,
            ]);

            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui produk.', 500);
            }

            $this->db->transCommit();
        } catch (DatabaseException $e) {
            $this->db->transRollback();
            if ($this->isForeignKeyNotFoundException($e)) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Validasi input gagal.',
                    422,
                    ['category_id' => 'Kategori yang dipilih tidak ditemukan.'],
                );
            }

            throw $e;
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        return $this->getById($id);
    }

    /**
     * @return array<string, mixed>
     */
    public function updateStock(int $id, int $stock): array
    {
        $this->db->transBegin();

        try {
            $locked = $this->lockProductOrFail($id);
            if ($locked['deleted_at'] !== null) {
                throw new ApiDomainException(
                    'PRODUCT_ARCHIVED',
                    'Stok produk yang diarsipkan tidak dapat diubah. Pulihkan arsip terlebih dahulu.',
                    409,
                );
            }

            $this->db->table('products')->where('id', $id)->update([
                'stock'      => $stock,
                'updated_at' => date('Y-m-d H:i:s'),
            ]);
            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui stok produk.', 500);
            }

            $this->db->transCommit();
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        return $this->getById($id);
    }

    /**
     * Soft delete / arsipkan produk (RULE-12: dilarang hard delete).
     *
     * @return array<string, mixed>
     */
    public function softDelete(int $id): array
    {
        $this->db->transBegin();

        try {
            $locked = $this->lockProductOrFail($id);
            $now    = date('Y-m-d H:i:s');

            if ($locked['deleted_at'] === null) {
                $this->db->table('products')->where('id', $id)->update([
                    'is_active'  => 0,
                    'deleted_at' => $now,
                    'updated_at' => $now,
                ]);
            }

            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal mengarsipkan produk.', 500);
            }

            $this->db->transCommit();
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        return $this->getById($id);
    }

    /**
     * Pulihkan produk dari arsip via Query Builder eksplisit (menghindari bypass $protectFields CI4).
     *
     * @return array<string, mixed>
     */
    public function restore(int $id): array
    {
        $this->db->transBegin();

        try {
            $locked = $this->lockProductOrFail($id);
            if ($locked['deleted_at'] === null) {
                throw new ApiDomainException(
                    'PRODUCT_NOT_ARCHIVED',
                    'Produk ini tidak sedang berada dalam status arsip.',
                    409,
                );
            }

            $this->db->table('products')->where('id', $id)->update([
                'deleted_at' => null,
                'is_active'  => 1,
                'updated_at' => date('Y-m-d H:i:s'),
            ]);
            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memulihkan produk dari arsip.', 500);
            }

            $this->db->transCommit();
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        return $this->getById($id);
    }

    /**
     * @return array<string, mixed>
     */
    private function lockProductOrFail(int $id): array
    {
        $locked = $this->db->query('SELECT id, deleted_at FROM products WHERE id = ? FOR UPDATE', [$id])->getRowArray();
        if (! is_array($locked)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        return $locked;
    }

    /**
     * @param array{
     *     page: int,
     *     per_page: int,
     *     search: ?string,
     *     category_id: ?int,
     *     status: string,
     *     low_stock: bool
     * } $filters
     */
    private function applyFilters(BaseBuilder $builder, array $filters): void
    {
        switch ($filters['status']) {
            case 'active':
                $builder->where('p.deleted_at IS NULL', null, false)
                    ->where('p.is_active', 1);
                break;
            case 'inactive':
                $builder->where('p.deleted_at IS NULL', null, false)
                    ->where('p.is_active', 0);
                break;
            case 'archived':
                $builder->where('p.deleted_at IS NOT NULL', null, false);
                break;
            case 'all':
            default:
                break;
        }

        if ($filters['category_id'] !== null) {
            $builder->where('p.category_id', $filters['category_id']);
        }

        if ($filters['low_stock']) {
            $builder->where('p.stock <=', self::LOW_STOCK_THRESHOLD);
            if ($filters['status'] !== 'archived') {
                $builder->where('p.deleted_at IS NULL', null, false);
            }
        }

        if ($filters['search'] !== null && $filters['search'] !== '') {
            $escaped = $this->db->escapeLikeString($filters['search']);
            $pattern = '%' . $escaped . '%';
            $builder->where("p.name LIKE " . $this->db->escape($pattern) . " ESCAPE '!'", null, false);
        }
    }

    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    private function hydrateSingleProduct(array $row): array
    {
        $categoryRow = $this->categories->find((int) $row['category_id']);
        $category    = is_array($categoryRow) ? CategoryDto::summaryFromRow($categoryRow) : null;
        $imagesMap   = $this->loadImagesByProductIds([(int) $row['id']]);

        return ProductDto::fromRow($row, $category, $imagesMap[(int) $row['id']] ?? []);
    }

    /**
     * @param list<int> $productIds
     *
     * @return array<int, list<array<string, mixed>>>
     */
    private function loadImagesByProductIds(array $productIds): array
    {
        if ($productIds === []) {
            return [];
        }

        $rows = $this->images
            ->whereIn('product_id', $productIds)
            ->orderBy('is_primary', 'DESC')
            ->orderBy('sort_order', 'ASC')
            ->orderBy('id', 'ASC')
            ->findAll();

        $grouped = [];
        foreach ($rows as $img) {
            $pid             = (int) $img['product_id'];
            $grouped[$pid][] = ProductImageDto::fromRow($img);
        }

        return $grouped;
    }

    private function isDuplicateEntryException(DatabaseException $e): bool
    {
        return (int) $e->getCode() === 1062 || str_contains($e->getMessage(), '1062') || str_contains(strtolower($e->getMessage()), 'duplicate entry');
    }

    private function isForeignKeyNotFoundException(DatabaseException $e): bool
    {
        return (int) $e->getCode() === 1452 || str_contains($e->getMessage(), '1452') || str_contains(strtolower($e->getMessage()), 'foreign key constraint');
    }
}
