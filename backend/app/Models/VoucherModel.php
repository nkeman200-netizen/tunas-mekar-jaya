<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class VoucherModel extends Model
{
    protected $table          = 'vouchers';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useTimestamps  = false;
    protected $useSoftDeletes = false;

    protected $allowedFields = [
        'code',
        'name',
        'description',
        'discount_type',
        'discount_value',
        'max_discount_amount',
        'min_purchase',
        'quota',
        'used_count',
        'starts_at',
        'expires_at',
        'is_active',
        'created_by',
        'created_at',
        'updated_at',
    ];
}
