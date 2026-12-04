<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class StoreSettingModel extends Model
{
    protected $table            = 'store_settings';
    protected $primaryKey       = 'id';
    protected $useAutoIncrement = false;
    protected $returnType       = 'array';
    protected $useSoftDeletes   = false;
    protected $protectFields    = true;
    protected $allowedFields    = [
        'id',
        'store_name',
        'origin_province_id',
        'origin_city_id',
        'origin_subdistrict_id',
        'origin_label',
        'protective_packaging_fee',
        'whatsapp_number',
        'store_address',
    ];

    protected $useTimestamps = true;
    protected $dateFormat    = 'datetime';
    protected $createdField  = 'created_at';
    protected $updatedField  = 'updated_at';
}
