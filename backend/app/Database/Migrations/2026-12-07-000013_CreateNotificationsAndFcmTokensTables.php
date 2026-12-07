<?php

declare(strict_types=1);

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

final class CreateNotificationsAndFcmTokensTables extends Migration
{
    public function up(): void
    {
        // 1. Tabel fcm_tokens
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'user_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'token_hash' => [
                'type'       => 'CHAR',
                'constraint' => 64,
            ],
            'token' => [
                'type'       => 'VARCHAR',
                'constraint' => 512,
            ],
            'platform' => [
                'type'       => 'ENUM',
                'constraint' => ['android', 'ios', 'web', 'other'],
                'default'    => 'android',
            ],
            'device_name' => [
                'type'       => 'VARCHAR',
                'constraint' => 100,
                'null'       => true,
            ],
            'is_active' => [
                'type'       => 'TINYINT',
                'unsigned'   => true,
                'default'    => 1,
            ],
            'last_seen_at' => [
                'type' => 'DATETIME',
            ],
            'created_at' => [
                'type' => 'DATETIME',
            ],
            'updated_at' => [
                'type' => 'DATETIME',
            ],
        ]);
        $this->forge->addKey('id', true);
        $this->forge->addUniqueKey('token_hash', 'uniq_fcm_tokens_hash');
        $this->forge->addKey(['user_id', 'is_active', 'last_seen_at'], false, false, 'idx_fcm_tokens_user_active_seen');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'CASCADE', 'CASCADE', 'fk_fcm_tokens_user');
        $this->forge->createTable('fcm_tokens', true, ['ENGINE' => 'InnoDB']);

        // 2. Tabel notifications
        $this->forge->addField([
            'id' => [
                'type'           => 'BIGINT',
                'unsigned'       => true,
                'auto_increment' => true,
            ],
            'user_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
            ],
            'order_id' => [
                'type'     => 'BIGINT',
                'unsigned' => true,
                'null'     => true,
            ],
            'event_key' => [
                'type'       => 'VARCHAR',
                'constraint' => 120,
                'null'       => true,
            ],
            'type' => [
                'type'       => 'VARCHAR',
                'constraint' => 50,
            ],
            'title' => [
                'type'       => 'VARCHAR',
                'constraint' => 150,
            ],
            'body' => [
                'type'       => 'VARCHAR',
                'constraint' => 500,
            ],
            'data_json' => [
                'type' => 'TEXT',
                'null' => true,
            ],
            'is_read' => [
                'type'     => 'TINYINT',
                'unsigned' => true,
                'default'  => 0,
            ],
            'read_at' => [
                'type' => 'DATETIME',
                'null' => true,
            ],
            'created_at' => [
                'type' => 'DATETIME',
            ],
            'updated_at' => [
                'type' => 'DATETIME',
            ],
        ]);
        $this->forge->addKey('id', true);
        $this->forge->addUniqueKey(['user_id', 'event_key'], 'uniq_notifications_user_event');
        $this->forge->addKey(['user_id', 'is_read', 'id'], false, false, 'idx_notifications_user_read_id');
        $this->forge->addKey('order_id', false, false, 'idx_notifications_order_id');
        $this->forge->addForeignKey('user_id', 'users', 'id', 'CASCADE', 'CASCADE', 'fk_notifications_user');
        $this->forge->addForeignKey('order_id', 'orders', 'id', 'CASCADE', 'SET NULL', 'fk_notifications_order');
        $this->forge->createTable('notifications', true, ['ENGINE' => 'InnoDB']);
    }

    public function down(): void
    {
        $this->forge->dropTable('notifications', true);
        $this->forge->dropTable('fcm_tokens', true);
    }
}
