<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class CartItemModel extends Model
{
    protected $table          = 'cart_items';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useTimestamps  = true;
    protected $useSoftDeletes = false;

    protected $allowedFields = [
        'user_id',
        'product_id',
        'quantity',
    ];
}
