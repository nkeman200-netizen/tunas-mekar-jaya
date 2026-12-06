<?php

declare(strict_types=1);

namespace App\Services\Catalog;

use App\DTO\ProductImageDto;
use App\Exceptions\ApiDomainException;
use App\Models\ProductImageModel;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\HTTP\Files\UploadedFile;
use Config\Database;

final class AdminProductImageService
{
    public const MAX_IMAGES_PER_PRODUCT = 5;

    private readonly BaseConnection $db;
    private readonly ProductImageModel $images;

    public function __construct(
        private readonly ProductImageStorageInterface $storage,
        ?BaseConnection $db = null,
    ) {
        $this->db     = $db ?? Database::connect();
        $this->images = new ProductImageModel($this->db);
    }

    /**
     * @return array<string, mixed>
     */
    public function uploadImage(int $productId, UploadedFile $file, bool $requestPrimary = false): array
    {
        // Validasi & simpan file fisik di luar row-lock InnoDB agar tidak memperpanjang lock contention.
        // Bila transaksi DB gagal (404/409/422/500), blok catch otomatis membersihkan file agar 0 orphan file.
        $storedUrl = $this->storage->store($file);
        $this->db->transBegin();

        try {
            $this->lockActiveProductOrFail($productId);

            $existing = $this->db->table('product_images')
                ->select('id, sort_order, is_primary')
                ->where('product_id', $productId)
                ->orderBy('sort_order', 'ASC')
                ->orderBy('id', 'ASC')
                ->get()
                ->getResultArray();

            if (count($existing) >= self::MAX_IMAGES_PER_PRODUCT) {
                throw new ApiDomainException(
                    'IMAGE_LIMIT_EXCEEDED',
                    'Maksimal 5 foto per produk. Hapus foto lama terlebih dahulu sebelum mengunggah foto baru.',
                    422,
                    ['image' => 'Batas maksimal 5 foto per produk telah tercapai.'],
                );
            }

            $isFirst   = $existing === [];
            $isPrimary = $isFirst || $requestPrimary;

            if ($isPrimary && ! $isFirst) {
                $this->db->table('product_images')
                    ->where('product_id', $productId)
                    ->update([
                        'is_primary' => 0,
                        'updated_at' => date('Y-m-d H:i:s'),
                    ]);
            }

            $maxSort = -1;
            foreach ($existing as $row) {
                $maxSort = max($maxSort, (int) $row['sort_order']);
            }
            $nextSort = $isFirst ? 0 : ($maxSort + 1);

            $insertedId = $this->images->insert([
                'product_id' => $productId,
                'image_url'  => $storedUrl,
                'is_primary' => $isPrimary ? 1 : 0,
                'sort_order' => $nextSort,
            ], true);

            if ($insertedId === false || $this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menyimpan metadata foto produk.', 500);
            }

            if ($this->db->transCommit() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal mengonfirmasi penyimpanan foto produk.', 500);
            }
        } catch (\Throwable $e) {
            $this->db->transRollback();
            $this->storage->delete($storedUrl);

            throw $e;
        }

        $created = $this->images->find((int) $insertedId);
        if (! is_array($created)) {
            throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Metadata foto produk tidak ditemukan setelah disimpan.', 500);
        }

        return ProductImageDto::fromRow($created);
    }

    /**
     * @return array<string, mixed>
     */
    public function setPrimary(int $productId, int $imageId): array
    {
        $this->db->transBegin();

        try {
            $this->lockActiveProductOrFail($productId);

            $target = $this->db->table('product_images')
                ->where('id', $imageId)
                ->where('product_id', $productId)
                ->get()
                ->getRowArray();

            if (! is_array($target)) {
                throw new ApiDomainException('NOT_FOUND', 'Foto produk tidak ditemukan.', 404);
            }

            $now = date('Y-m-d H:i:s');
            $this->db->table('product_images')
                ->where('product_id', $productId)
                ->update(['is_primary' => 0, 'updated_at' => $now]);

            $this->db->table('product_images')
                ->where('id', $imageId)
                ->where('product_id', $productId)
                ->update(['is_primary' => 1, 'updated_at' => $now]);

            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal memperbarui foto utama produk.', 500);
            }

            $this->db->transCommit();
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        $updated = $this->images->find($imageId);
        if (! is_array($updated)) {
            throw new ApiDomainException('NOT_FOUND', 'Foto produk tidak ditemukan.', 404);
        }

        return ProductImageDto::fromRow($updated);
    }

    public function deleteImage(int $productId, int $imageId): void
    {
        $deletedUrl = null;
        $this->db->transBegin();

        try {
            $this->lockActiveProductOrFail($productId);

            $target = $this->db->table('product_images')
                ->where('id', $imageId)
                ->where('product_id', $productId)
                ->get()
                ->getRowArray();

            if (! is_array($target)) {
                throw new ApiDomainException('NOT_FOUND', 'Foto produk tidak ditemukan.', 404);
            }

            $deletedUrl = (string) $target['image_url'];
            $wasPrimary = ((int) $target['is_primary']) === 1;

            $this->db->table('product_images')
                ->where('id', $imageId)
                ->where('product_id', $productId)
                ->delete();

            if ($wasPrimary) {
                $nextPrimary = $this->db->table('product_images')
                    ->where('product_id', $productId)
                    ->orderBy('sort_order', 'ASC')
                    ->orderBy('id', 'ASC')
                    ->limit(1)
                    ->get()
                    ->getRowArray();

                if (is_array($nextPrimary)) {
                    $this->db->table('product_images')
                        ->where('id', (int) $nextPrimary['id'])
                        ->update([
                            'is_primary' => 1,
                            'updated_at' => date('Y-m-d H:i:s'),
                        ]);
                }
            }

            if ($this->db->transStatus() === false) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menghapus foto produk.', 500);
            }

            $this->db->transCommit();
        } catch (\Throwable $e) {
            $this->db->transRollback();

            throw $e;
        }

        if ($deletedUrl !== null) {
            $this->storage->delete($deletedUrl);
        }
    }

    private function lockActiveProductOrFail(int $productId): void
    {
        $locked = $this->db->query('SELECT id, deleted_at FROM products WHERE id = ? FOR UPDATE', [$productId])->getRowArray();
        if (! is_array($locked)) {
            throw new ApiDomainException('NOT_FOUND', 'Produk tidak ditemukan.', 404);
        }

        if ($locked['deleted_at'] !== null) {
            throw new ApiDomainException(
                'PRODUCT_ARCHIVED',
                'Foto produk yang diarsipkan tidak dapat dimodifikasi. Pulihkan arsip terlebih dahulu.',
                409,
            );
        }
    }
}
