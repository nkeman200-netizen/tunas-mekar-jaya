<?php

declare(strict_types=1);

namespace App\Models;

use CodeIgniter\Model;

final class OrderModel extends Model
{
    protected $table          = 'orders';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useTimestamps  = true;
    protected $useSoftDeletes = false;

    protected $allowedFields = [
        'order_code',
        'user_id',
        'fulfillment_method',
        'status',
        'payment_status',
        'refund_status',
        'subtotal',
        'shipping_cost',
        'protective_packaging_fee',
        'discount_amount',
        'voucher_code',
        'voucher_id',
        'total_amount',
        'total_weight_grams',
        'courier_code',
        'courier_name',
        'courier_service',
        'courier_etd',
        'tracking_number',
        'shipping_recipient_name',
        'shipping_recipient_phone',
        'shipping_province_id',
        'shipping_province_name',
        'shipping_city_id',
        'shipping_city_name',
        'shipping_subdistrict_id',
        'shipping_subdistrict_name',
        'shipping_postal_code',
        'shipping_full_address',
        'handling_notes',
        'snap_token',
        'snap_redirect_url',
        'midtrans_transaction_id',
        'payment_type',
        'expires_at',
        'paid_at',
        'shipped_at',
        'completed_at',
        'cancelled_at',
        'cancellation_reason',
        'cancellation_requested_at',
        'cancellation_reviewed_by',
        'cancellation_reviewed_at',
        'stock_restored_at',
    ];
}
