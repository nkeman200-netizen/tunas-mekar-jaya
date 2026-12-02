<?php

declare(strict_types=1);

namespace App\Database\Seeds;

use App\Models\CategoryModel;
use App\Models\ProductImageModel;
use App\Models\ProductModel;
use CodeIgniter\Database\Seeder;
use RuntimeException;

final class CatalogSampleSeeder extends Seeder
{
    public function run(): void
    {
        if (! in_array(ENVIRONMENT, ['development', 'testing'], true)) {
            throw new RuntimeException(
                'CatalogSampleSeeder hanya boleh dijalankan pada environment development atau testing.'
            );
        }

        $categoryModel = new CategoryModel($this->db);
        $productModel  = new ProductModel($this->db);
        $imageModel    = new ProductImageModel($this->db);

        $categories = [
            [
                'name'        => 'Tanaman Hias Daun',
                'slug'        => 'tanaman-hias-daun',
                'description' => 'Koleksi tanaman hias daun indoor dan outdoor segar pilihan kios.',
                'is_active'   => 1,
            ],
            [
                'name'        => 'Bunga Potong',
                'slug'        => 'bunga-potong',
                'description' => 'Rangkaian bunga potong segar untuk hadiah dan dekorasi ruangan.',
                'is_active'   => 1,
            ],
            [
                'name'        => 'Media Tanam, Pupuk & Pot',
                'slug'        => 'media-pupuk-pot',
                'description' => 'Perlengkapan berkebun, media tanam organik, pupuk, dan pot.',
                'is_active'   => 1,
            ],
        ];

        $categoryIds = [];
        foreach ($categories as $category) {
            $existing = $categoryModel->where('slug', $category['slug'])->first();
            if ($existing !== null) {
                $categoryIds[$category['slug']] = (int) $existing['id'];
                continue;
            }

            $insertedCategoryId = $categoryModel->insert($category, true);
            if ($insertedCategoryId === false) {
                throw new RuntimeException("Gagal menyimpan kategori seeder '{$category['slug']}'.");
            }
            $categoryIds[$category['slug']] = (int) $insertedCategoryId;
        }

        $products = [
            [
                'category_slug'           => 'tanaman-hias-daun',
                'name'                    => 'Monstera Deliciosa Pot 20cm',
                'slug'                    => 'monstera-deliciosa',
                'description'             => 'Tanaman hias daun tropis berdaun sobek alami, sehat, dan berakar mapan.',
                'price'                   => 145000,
                'stock'                   => 12,
                'weight_grams'            => 1200,
                'pot_size'                => 'Pot 20 cm',
                'leaf_condition'          => '5-7 helai daun segar hijau pekat',
                'growing_medium'          => 'Sekam bakar, cocopeat, andam',
                'care_tips'               => 'Letakkan di cahaya terang tidak langsung, siram 2-3 kali seminggu.',
                'butuh_kemasan_protektif' => 1,
                'is_active'               => 1,
                'image_url'               => '/assets/samples/monstera-deliciosa.jpg',
            ],
            [
                'category_slug'           => 'bunga-potong',
                'name'                    => 'Bouquet Mawar Putih Segar',
                'slug'                    => 'bouquet-mawar-putih',
                'description'             => 'Rangkaian 10 tangkai mawar putih segar pilihan untuk momen spesial.',
                'price'                   => 120000,
                'stock'                   => 8,
                'weight_grams'            => 600,
                'pot_size'                => null,
                'leaf_condition'          => 'Kelopak mekar segar panen pagi',
                'growing_medium'          => 'Floral foam lembap',
                'care_tips'               => 'Jauhkan dari sinar matahari langsung dan semprot air halus setiap pagi.',
                'butuh_kemasan_protektif' => 1,
                'is_active'               => 1,
                'image_url'               => '/assets/samples/bouquet-mawar-putih.jpg',
            ],
            [
                'category_slug'           => 'media-pupuk-pot',
                'name'                    => 'Media Tanam Sekam Bakar Organik 5 Kg',
                'slug'                    => 'media-tanam-sekam-bakar-5kg',
                'description'             => 'Media tanam poros siap pakai campuran sekam bakar steril dan kompos organik.',
                'price'                   => 25000,
                'stock'                   => 40,
                'weight_grams'            => 5000,
                'pot_size'                => null,
                'leaf_condition'          => null,
                'growing_medium'          => null,
                'care_tips'               => null,
                'butuh_kemasan_protektif' => 0,
                'is_active'               => 1,
                'image_url'               => '/assets/samples/media-tanam-sekam-bakar.jpg',
            ],
        ];

        foreach ($products as $item) {
            $categorySlug = $item['category_slug'];
            $imageUrl     = $item['image_url'];
            unset($item['category_slug'], $item['image_url']);

            $item['category_id'] = $categoryIds[$categorySlug];

            // Wajib withDeleted() agar tetap idempoten walau produk sampel pernah di-soft-delete
            $existingProduct = $productModel->withDeleted()->where('slug', $item['slug'])->first();
            if ($existingProduct !== null) {
                $productId = (int) $existingProduct['id'];
            } else {
                $insertedProductId = $productModel->insert($item, true);
                if ($insertedProductId === false) {
                    throw new RuntimeException("Gagal menyimpan produk seeder '{$item['slug']}'.");
                }
                $productId = (int) $insertedProductId;
            }

            $existingImage = $imageModel
                ->where('product_id', $productId)
                ->where('image_url', $imageUrl)
                ->first();

            if ($existingImage === null) {
                $insertedImageId = $imageModel->insert([
                    'product_id' => $productId,
                    'image_url'  => $imageUrl,
                    'is_primary' => 1,
                    'sort_order' => 0,
                ]);
                if ($insertedImageId === false) {
                    throw new RuntimeException("Gagal menyimpan gambar produk seeder '{$item['slug']}'.");
                }
            }
        }
    }
}
