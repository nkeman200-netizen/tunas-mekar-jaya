<?php

declare(strict_types=1);

namespace App\Services\Catalog;

use CodeIgniter\HTTP\Files\UploadedFile;

interface ProductImageStorageInterface
{
    /**
     * Memvalidasi & menyimpan foto produk lalu mengembalikan URL relatif (mis. /uploads/products/<hex>.jpg).
     */
    public function store(UploadedFile $file): string;

    /**
     * Menghapus file fisik secara aman jika URL cocok dengan direktori storage yang dikelola.
     */
    public function delete(string $imageUrl): void;
}
