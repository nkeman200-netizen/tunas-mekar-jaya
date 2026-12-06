<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use Throwable;

final class CartService
{
    public const MAX_QUANTITY_PER_ITEM = 99;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(?BaseConnection $db = null)
    {
        /** @var BaseConnection<object, object> $conn */
        $conn     = $db ?? db_connect();
        $this->db = $conn;
    }

    /**
     * @return array<string, mixed>
     */
    public function getCart(int $userId): array
    {
        $rows = $this->db->table('cart_items ci')
            ->select(
                'ci.id, ci.product_id, ci.quantity, ci.updated_at, ' .
                'p.name AS product_name, p.slug AS product_slug, p.price, p.stock, ' .
                'p.weight_grams, p.butuh_kemasan_protektif, p.is_active, p.deleted_at, ' .
                'c.is_active AS category_is_active'
            )
            ->join('products p', 'p.id = ci.product_id', 'inner')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('ci.user_id', $userId)
            ->orderBy('ci.updated_at', 'DESC')
            ->orderBy('ci.id', 'DESC')
            ->get()
            ->getResultArray();

        $productIds = array_values(array_unique(array_map(
            static fn (array $r): int => (int) $r['product_id'],
            $rows,
        )));

        $imageMap = $this->loadPrimaryImages($productIds);

        $items         = [];
        $totalQuantity = 0;
        $subtotal      = 0;

        foreach ($rows as $row) {
            $productId   = (int) $row['product_id'];
            $price       = (int) $row['price'];
            $stock       = (int) $row['stock'];
            $quantity    = (int) $row['quantity'];
            $isAvailable = ((int) $row['is_active'] === 1)
                && ((int) $row['category_is_active'] === 1)
                && ($row['deleted_at'] === null)
                && ($stock >= $quantity);
            $lineTotal   = $price * $quantity;

            $items[] = [
                'id'                      => (int) $row['id'],
                'product_id'              => $productId,
                'product_name'            => (string) $row['product_name'],
                'product_slug'            => (string) $row['product_slug'],
                'product_image_url'       => $imageMap[$productId] ?? null,
                'unit_price'              => $price,
                'stock'                   => $stock,
                'weight_grams'            => (int) $row['weight_grams'],
                'butuh_kemasan_protektif' => (bool) ((int) $row['butuh_kemasan_protektif']),
                'quantity'                => $quantity,
                'line_subtotal'           => $lineTotal,
                'is_available'            => $isAvailable,
            ];

            $totalQuantity += $quantity;
            $subtotal      += $lineTotal;
        }

        return [
            'items'          => $items,
            'total_items'    => count($items),
            'total_quantity' => $totalQuantity,
            'subtotal'       => $subtotal,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function addItem(int $userId, int $productId, int $quantity): array
    {
        if ($quantity < 1 || $quantity > self::MAX_QUANTITY_PER_ITEM) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Kuantitas harus antara 1 sampai 99.',
                422,
                ['quantity' => 'Kuantitas harus antara 1 sampai 99.'],
            );
        }

        $this->db->transBegin();

        try {
            // Mutex tingkat user seragam dengan OrderTrackingService::buyAgain() untuk mencegah deadlock cart_items
            $this->db->query('SELECT id FROM users WHERE id = ? FOR UPDATE', [$userId])->getRowArray();

            $product = $this->findActiveProductOrFail($productId);
            $stock   = (int) $product['stock'];

            $existing = $this->db->query(
                'SELECT id, quantity FROM cart_items WHERE user_id = ? AND product_id = ? FOR UPDATE',
                [$userId, $productId],
            )->getRowArray();

            $newQty = $existing !== null ? ((int) $existing['quantity'] + $quantity) : $quantity;
            if ($newQty > self::MAX_QUANTITY_PER_ITEM) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    'Kuantitas maksimum per produk adalah 99.',
                    422,
                    ['quantity' => 'Kuantitas maksimum per produk adalah 99.'],
                );
            }

            if ($newQty > $stock) {
                throw new ApiDomainException(
                    'INSUFFICIENT_STOCK',
                    "Stok produk '{$product['name']}' tersisa {$stock} unit.",
                    409,
                );
            }

            $now = gmdate('Y-m-d H:i:s');
            if ($existing !== null) {
                $this->db->table('cart_items')
                    ->where('id', (int) $existing['id'])
                    ->update([
                        'quantity'   => $newQty,
                        'updated_at' => $now,
                    ]);
            } else {
                $this->db->table('cart_items')->insert([
                    'user_id'    => $userId,
                    'product_id' => $productId,
                    'quantity'   => $newQty,
                    'created_at' => $now,
                    'updated_at' => $now,
                ]);
            }

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();
                throw new ApiDomainException('CART_UPDATE_FAILED', 'Gagal memperbarui keranjang.', 500);
            }

            $this->db->transCommit();
        } catch (ApiDomainException $e) {
            $this->db->transRollback();
            throw $e;
        } catch (Throwable) {
            $this->db->transRollback();
            throw new ApiDomainException('CART_UPDATE_FAILED', 'Gagal memperbarui keranjang.', 500);
        }

        return $this->getCart($userId);
    }

    /**
     * @return array<string, mixed>
     */
    public function updateItem(int $userId, int $cartItemId, int $quantity): array
    {
        if ($quantity < 1 || $quantity > self::MAX_QUANTITY_PER_ITEM) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Kuantitas harus antara 1 sampai 99.',
                422,
                ['quantity' => 'Kuantitas harus antara 1 sampai 99.'],
            );
        }

        $existing = $this->db->table('cart_items')
            ->where('id', $cartItemId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if ($existing === null) {
            throw new ApiDomainException('CART_ITEM_NOT_FOUND', 'Item keranjang tidak ditemukan.', 404);
        }

        $product = $this->findActiveProductOrFail((int) $existing['product_id']);
        $stock   = (int) $product['stock'];
        if ($quantity > $stock) {
            throw new ApiDomainException(
                'INSUFFICIENT_STOCK',
                "Stok produk '{$product['name']}' tersisa {$stock} unit.",
                409,
            );
        }

        $this->db->table('cart_items')
            ->where('id', $cartItemId)
            ->where('user_id', $userId)
            ->update([
                'quantity'   => $quantity,
                'updated_at' => gmdate('Y-m-d H:i:s'),
            ]);

        return $this->getCart($userId);
    }

    /**
     * @return array<string, mixed>
     */
    public function removeItem(int $userId, int $cartItemId): array
    {
        $existing = $this->db->table('cart_items')
            ->where('id', $cartItemId)
            ->where('user_id', $userId)
            ->get()
            ->getRowArray();

        if ($existing === null) {
            throw new ApiDomainException('CART_ITEM_NOT_FOUND', 'Item keranjang tidak ditemukan.', 404);
        }

        $this->db->table('cart_items')
            ->where('id', $cartItemId)
            ->where('user_id', $userId)
            ->delete();

        return $this->getCart($userId);
    }

    /**
     * @return array<string, mixed>
     */
    private function findActiveProductOrFail(int $productId): array
    {
        $product = $this->db->table('products p')
            ->select('p.*')
            ->join('categories c', 'c.id = p.category_id', 'inner')
            ->where('p.id', $productId)
            ->where('p.deleted_at', null)
            ->where('p.is_active', 1)
            ->where('c.is_active', 1)
            ->get()
            ->getRowArray();

        if ($product === null) {
            throw new ApiDomainException('PRODUCT_UNAVAILABLE', 'Produk tidak ditemukan atau sedang tidak aktif.', 404);
        }

        return $product;
    }

    /**
     * @param list<int> $productIds
     *
     * @return array<int, string>
     */
    private function loadPrimaryImages(array $productIds): array
    {
        if ($productIds === []) {
            return [];
        }

        $rows = $this->db->table('product_images')
            ->select('product_id, image_url')
            ->whereIn('product_id', $productIds)
            ->orderBy('is_primary', 'DESC')
            ->orderBy('sort_order', 'ASC')
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $map = [];
        foreach ($rows as $row) {
            $pid = (int) $row['product_id'];
            if (! isset($map[$pid]) && is_string($row['image_url']) && $row['image_url'] !== '') {
                $map[$pid] = $row['image_url'];
            }
        }

        return $map;
    }
}
