<?php

declare(strict_types=1);

namespace App\Services\Catalog;

use App\DTO\CategoryDto;
use App\Exceptions\ApiDomainException;
use App\Models\CategoryModel;
use App\Models\ProductModel;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use Config\Database;

final class AdminCategoryService
{
    private readonly BaseConnection $db;
    private readonly CategoryModel $categories;
    private readonly ProductModel $products;

    public function __construct(?BaseConnection $db = null)
    {
        $this->db         = $db ?? Database::connect();
        $this->categories = new CategoryModel($this->db);
        $this->products   = new ProductModel($this->db);
    }

    /**
     * @return list<array<string, mixed>>
     */
    public function listAll(): array
    {
        $rows = $this->db->table('categories c')
            ->select(
                'c.id, c.name, c.slug, c.description, c.is_active, c.created_at, c.updated_at, '
                . 'COALESCE(SUM(CASE WHEN p.id IS NOT NULL AND p.deleted_at IS NULL THEN 1 ELSE 0 END), 0) AS product_count, '
                . 'COALESCE(SUM(CASE WHEN p.id IS NOT NULL AND p.deleted_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS archived_product_count',
                false,
            )
            ->join('products p', 'p.category_id = c.id', 'left')
            ->groupBy('c.id, c.name, c.slug, c.description, c.is_active, c.created_at, c.updated_at')
            ->orderBy('c.name', 'ASC')
            ->orderBy('c.id', 'ASC')
            ->get()
            ->getResultArray();

        $result = [];
        foreach ($rows as $row) {
            $result[] = CategoryDto::fromRow(
                $row,
                (int) ($row['product_count'] ?? 0),
                (int) ($row['archived_product_count'] ?? 0),
            );
        }

        return $result;
    }

    /**
     * @param array{name: string, description: ?string, is_active: bool} $input
     *
     * @return array<string, mixed>
     */
    public function create(array $input): array
    {
        $maxAttempts = 5;
        $insertedId  = null;

        for ($attempt = 1; $attempt <= $maxAttempts; $attempt++) {
            $slug = CatalogSlugGenerator::generateUnique(
                $input['name'],
                'kategori',
                120,
                fn (string $candidate): bool => $this->categories->where('slug', $candidate)->countAllResults() > 0,
            );

            try {
                $id = $this->categories->insert([
                    'name'        => $input['name'],
                    'slug'        => $slug,
                    'description' => $input['description'],
                    'is_active'   => $input['is_active'] ? 1 : 0,
                ], true);

                if ($id !== false) {
                    $insertedId = (int) $id;
                    break;
                }

                $dbError = $this->db->error();
                if (((int) ($dbError['code'] ?? 0)) === 1062 && $attempt < $maxAttempts) {
                    continue;
                }
                break;
            } catch (DatabaseException $e) {
                if ($this->isDuplicateEntryException($e) && $attempt < $maxAttempts) {
                    continue;
                }

                throw $e;
            }
        }

        if ($insertedId === null) {
            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menyimpan kategori.', 500);
        }

        $created = $this->categories->find($insertedId);
        if (! is_array($created)) {
            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Kategori baru tidak dapat dibaca kembali.', 500);
        }

        return CategoryDto::fromRow($created, 0, 0);
    }

    /**
     * @param array{name: string, description: ?string, is_active: bool} $input
     *
     * @return array<string, mixed>
     */
    public function update(int $id, array $input): array
    {
        $existing = $this->categories->find($id);
        if (! is_array($existing)) {
            throw new ApiDomainException('NOT_FOUND', 'Kategori tidak ditemukan.', 404);
        }

        // Slug bersifat immutable pada PUT agar tautan katalog publik tidak berubah
        $this->categories->update($id, [
            'name'        => $input['name'],
            'description' => $input['description'],
            'is_active'   => $input['is_active'] ? 1 : 0,
        ]);

        $updated = $this->categories->find($id);
        if (! is_array($updated)) {
            throw new ApiDomainException('NOT_FOUND', 'Kategori tidak ditemukan.', 404);
        }

        return $this->hydrateWithCounts($updated);
    }

    public function delete(int $id): void
    {
        $this->db->transBegin();

        try {
            $locked = $this->db->query('SELECT id FROM categories WHERE id = ? FOR UPDATE', [$id])->getRowArray();
            if (! is_array($locked)) {
                throw new ApiDomainException('NOT_FOUND', 'Kategori tidak ditemukan.', 404);
            }

            $productCount = $this->products->withDeleted()->where('category_id', $id)->countAllResults();
            if ($productCount > 0) {
                throw new ApiDomainException(
                    'CATEGORY_IN_USE',
                    'Kategori tidak dapat dihapus karena masih digunakan oleh produk (termasuk arsip). Nonaktifkan kategori sebagai gantinya.',
                    409,
                );
            }

            $this->db->table('categories')->where('id', $id)->delete();
            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menghapus kategori.', 500);
            }

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->db->transRollback();

            throw $e;
        } catch (DatabaseException $e) {
            $this->db->transRollback();
            if ($this->isForeignKeyConstraintException($e)) {
                throw new ApiDomainException(
                    'CATEGORY_IN_USE',
                    'Kategori tidak dapat dihapus karena masih digunakan oleh produk.',
                    409,
                );
            }

            throw $e;
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }
    }

    /**
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>
     */
    private function hydrateWithCounts(array $row): array
    {
        $id = (int) $row['id'];
        $agg = $this->db->table('products')
            ->select(
                'COALESCE(SUM(CASE WHEN deleted_at IS NULL THEN 1 ELSE 0 END), 0) AS product_count, '
                . 'COALESCE(SUM(CASE WHEN deleted_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS archived_product_count',
                false,
            )
            ->where('category_id', $id)
            ->get()
            ->getRowArray();

        return CategoryDto::fromRow(
            $row,
            (int) ($agg['product_count'] ?? 0),
            (int) ($agg['archived_product_count'] ?? 0),
        );
    }

    private function isDuplicateEntryException(DatabaseException $e): bool
    {
        return (int) $e->getCode() === 1062 || str_contains($e->getMessage(), '1062') || str_contains(strtolower($e->getMessage()), 'duplicate entry');
    }

    private function isForeignKeyConstraintException(DatabaseException $e): bool
    {
        return (int) $e->getCode() === 1451 || str_contains($e->getMessage(), '1451') || str_contains(strtolower($e->getMessage()), 'foreign key constraint');
    }
}
