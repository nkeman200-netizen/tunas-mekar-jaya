<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateProductsTable extends Migration
{
    public function up(): void
    {
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'category_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'name' => [
                'type'       => 'VARCHAR',
                'constraint' => 160,
            ],
            'slug' => [
                'type'       => 'VARCHAR',
                'constraint' => 180,
            ],
            'description' => [
                'type' => 'TEXT',
            ],
            'price' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'stock' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'weight_grams' => [
                'type'     => 'INT',
                'unsigned' => true,
                'default'  => 100,
            ],
            'pot_size' => [
                'type'       => 'VARCHAR',
                'constraint' => 60,
                'null'       => true,
            ],
            'leaf_condition' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
                'null'       => true,
            ],
            'growing_medium' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
                'null'       => true,
            ],
            'care_tips' => [
                'type' => 'TEXT',
                'null' => true,
            ],
            'butuh_kemasan_protektif' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 0,
            ],
            'is_active' => [
                'type'       => 'TINYINT',
                'constraint' => 1,
                'unsigned'   => true,
                'default'    => 1,
            ],
            'created_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'updated_at' => [
                'type' => 'DATETIME',
                'null' => false,
            ],
            'deleted_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
        ]);

        $this->forge->addPrimaryKey('id');
        $this->forge->addUniqueKey('slug', 'uq_products_slug');
        $this->forge->addKey(['category_id', 'is_active', 'deleted_at'], false, false, 'idx_products_cat_active_deleted');
        $this->forge->addKey('price', false, false, 'idx_products_price');
        $this->forge->addKey('deleted_at', false, false, 'idx_products_deleted_at');
        $this->forge->addForeignKey('category_id', 'categories', 'id', 'CASCADE', 'RESTRICT', 'fk_products_category');
        $this->forge->createTable('products', true, ['ENGINE' => 'InnoDB']);
    }

    public function down(): void
    {
        $this->forge->dropTable('products', true);
    }
}
