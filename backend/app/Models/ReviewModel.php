<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class ReviewModel extends Model
{
    protected $table          = 'reviews';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useSoftDeletes = false;
    protected $useTimestamps  = false;
    protected $allowedFields  = [
        'order_id',
        'order_item_id',
        'product_id',
        'user_id',
        'rating',
        'comment',
        'is_hidden',
        'hidden_reason',
        'hidden_by',
        'hidden_at',
        'created_at',
        'updated_at',
    ];
}
