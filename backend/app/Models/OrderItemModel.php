<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class OrderItemModel extends Model
{
    protected $table          = 'order_items';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useTimestamps  = false;
    protected $useSoftDeletes = false;

    protected $allowedFields = [
        'order_id',
        'product_id',
        'product_name',
        'product_slug',
        'product_image_url',
        'unit_price',
        'weight_grams',
        'butuh_kemasan_protektif',
        'packaging_fee_per_unit',
        'quantity',
        'line_subtotal',
        'line_packaging_fee',
        'created_at',
    ];
}
