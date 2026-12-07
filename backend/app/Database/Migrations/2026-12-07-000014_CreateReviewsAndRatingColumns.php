<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateReviewsAndRatingColumns extends Migration
{
    public function up(): void
    {
        // 1. Kolom cache agregat rating pada tabel products (hanya menghitung ulasan is_hidden = 0)
        $this->forge->addColumn('products', [
            'rating_avg' => [
                'type'       => 'DECIMAL',
                'constraint' => '3,2',
                'unsigned'   => true,
                'default'    => '0.00',
                'null'       => false,
                'after'      => 'butuh_kemasan_protektif',
            ],
            'review_count' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 0,
                'null'     => false,
                'after'    => 'rating_avg',
            ],
        ]);

        // 2. Tabel reviews
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'order_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'order_item_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'product_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'user_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'rating' => [
                'type'       => 'TINYINT',
                'constraint' => 3,
                'unsigned'   => true,
            ],
            'comment' => [
                'type' => 'TEXT',
                'null' => true,
            ],
            'is_hidden' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 0,
            ],
            'hidden_reason' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
                'null'       => true,
            ],
            'hidden_by' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
            ],
            'hidden_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'created_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'updated_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
        ]);
        $this->forge->addKey('id', true);
        $this->forge->addUniqueKey('order_item_id', 'uniq_reviews_order_item');
        $this->forge->addKey('order_id', false, false, 'idx_reviews_order');
        $this->forge->addKey(['product_id', 'is_hidden', 'created_at'], false, false, 'idx_reviews_product_visible');
        $this->forge->addKey(['user_id', 'created_at'], false, false, 'idx_reviews_user_created');
        $this->forge->addKey(['is_hidden', 'created_at'], false, false, 'idx_reviews_hidden_created');
        $this->forge->addForeignKey('order_id', 'orders', 'id', 'CASCADE', 'CASCADE', 'fk_reviews_order');
        $this->forge->addForeignKey('order_item_id', 'order_items', 'id', 'CASCADE', 'CASCADE', 'fk_reviews_order_item');
        $this->forge->addForeignKey('product_id', 'products', 'id', 'CASCADE', 'CASCADE', 'fk_reviews_product');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'CASCADE', 'CASCADE', 'fk_reviews_user');
        $this->forge->addForeignKey('hidden_by', 'users', 'id', 'SET NULL', 'CASCADE', 'fk_reviews_hidden_by');
        $this->forge->createTable('reviews', true, ['ENGINE' => 'InnoDB']);

        // 3. Tabel review_images
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'review_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'image_url' => [
                'type'       => 'VARCHAR',
                'constraint' => 255,
            ],
            'sort_order' => [
                'type'       => 'TINYINT',
                'constraint' => 3,
                'unsigned'   => true,
                'default'    => 0,
            ],
            'created_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
        ]);
        $this->forge->addKey('id', true);
        $this->forge->addKey(['review_id', 'sort_order'], false, false, 'idx_review_images_review_sort');
        $this->forge->addForeignKey('review_id', 'reviews', 'id', 'CASCADE', 'CASCADE', 'fk_review_images_review');
        $this->forge->createTable('review_images', true, ['ENGINE' => 'InnoDB']);
    }

    public function down(): void
    {
        $this->forge->dropTable('review_images', true);
        $this->forge->dropTable('reviews', true);
        $this->forge->dropColumn('products', ['rating_avg', 'review_count']);
    }
}
