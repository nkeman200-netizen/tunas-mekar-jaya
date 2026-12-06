<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class RegionCacheModel extends Model
{
    protected $table            = 'region_cache';
    protected $primaryKey       = 'id';
    protected $useAutoIncrement = true;
    protected $returnType       = 'array';
    protected $useSoftDeletes   = false;
    protected $protectFields    = true;
    protected $allowedFields    = [
        'region_type',
        'region_id',
        'parent_id',
        'name',
        'cached_at',
    ];

    protected $useTimestamps = true;
    protected $dateFormat    = 'datetime';
    protected $createdField  = 'created_at';
    protected $updatedField  = 'updated_at';
}
