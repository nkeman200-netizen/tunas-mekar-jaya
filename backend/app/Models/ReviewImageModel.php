<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class ReviewImageModel extends Model
{
    protected $table          = 'review_images';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useSoftDeletes = false;
    protected $useTimestamps  = false;
    protected $allowedFields  = [
        'review_id',
        'image_url',
        'sort_order',
        'created_at',
    ];
}
