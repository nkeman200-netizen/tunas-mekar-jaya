<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class NotificationModel extends Model
{
    protected $table            = 'notifications';
    protected $primaryKey       = 'id';
    protected $returnType       = 'array';
    protected $useAutoIncrement = true;
    protected $useSoftDeletes   = false;
    protected $useTimestamps    = true;
    protected $createdField     = 'created_at';
    protected $updatedField     = 'updated_at';
    protected $allowedFields    = [
        'user_id',
        'order_id',
        'event_key',
        'type',
        'title',
        'body',
        'data_json',
        'is_read',
        'read_at',
    ];
}
