<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class FcmTokenModel extends Model
{
    protected $table            = 'fcm_tokens';
    protected $primaryKey       = 'id';
    protected $returnType       = 'array';
    protected $useAutoIncrement = true;
    protected $useSoftDeletes   = false;
    protected $useTimestamps    = true;
    protected $createdField     = 'created_at';
    protected $updatedField     = 'updated_at';
    protected $allowedFields    = [
        'user_id',
        'token_hash',
        'token',
        'platform',
        'device_name',
        'is_active',
        'last_seen_at',
    ];
}
