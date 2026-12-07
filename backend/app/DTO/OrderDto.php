<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeZone;

final class OrderDto
{
    /**
     * @param array<string, mixed>       $order
     * @param list<array<string, mixed>> $items
     * @param array<string, mixed>|null  $customer
     *
     * @return array<string, mixed>
     */
    public static function fromRows(array $order, array $items, ?array $customer = null): array
    {
        $shippingAddress = null;
        if (($order['fulfillment_method'] ?? '') === 'expedition' && ($order['shipping_recipient_name'] ?? null) !== null) {
            $shippingAddress = [
                'recipient_name'   => (string) $order['shipping_recipient_name'],
                'recipient_phone'  => (string) ($order['shipping_recipient_phone'] ?? ''),
                'province_id'      => $order['shipping_province_id'] !== null ? (int) $order['shipping_province_id'] : null,
                'province_name'    => $order['shipping_province_name'] !== null ? (string) $order['shipping_province_name'] : null,
                'city_id'          => $order['shipping_city_id'] !== null ? (int) $order['shipping_city_id'] : null,
                'city_name'        => $order['shipping_city_name'] !== null ? (string) $order['shipping_city_name'] : null,
                'subdistrict_id'   => $order['shipping_subdistrict_id'] !== null ? (int) $order['shipping_subdistrict_id'] : null,
                'subdistrict_name' => $order['shipping_subdistrict_name'] !== null ? (string) $order['shipping_subdistrict_name'] : null,
                'postal_code'      => $order['shipping_postal_code'] !== null ? (string) $order['shipping_postal_code'] : null,
                'full_address'     => (string) ($order['shipping_full_address'] ?? ''),
            ];
        }

        $mappedItems = [];
        foreach ($items as $item) {
            $mappedItems[] = [
                'id'                      => (int) $item['id'],
                'product_id'              => (int) $item['product_id'],
                'product_name'            => (string) $item['product_name'],
                'product_slug'            => (string) $item['product_slug'],
                'product_image_url'       => $item['product_image_url'] !== null ? (string) $item['product_image_url'] : null,
                'unit_price'              => (int) $item['unit_price'],
                'weight_grams'            => (int) $item['weight_grams'],
                'butuh_kemasan_protektif' => (bool) ((int) ($item['butuh_kemasan_protektif'] ?? 0)),
                'packaging_fee_per_unit'  => (int) ($item['packaging_fee_per_unit'] ?? 0),
                'quantity'                => (int) $item['quantity'],
                'line_subtotal'           => (int) $item['line_subtotal'],
                'line_packaging_fee'      => (int) ($item['line_packaging_fee'] ?? 0),
                'review'                  => $item['review'] ?? null,
            ];
        }

        return [
            'id'                        => (int) $order['id'],
            'order_code'                => (string) $order['order_code'],
            'midtrans_order_id'         => ($order['midtrans_order_id'] ?? null) !== null ? (string) $order['midtrans_order_id'] : null,
            'payment_attempt'           => (int) ($order['payment_attempt'] ?? 0),
            'user_id'                   => (int) $order['user_id'],
            'fulfillment_method'        => (string) $order['fulfillment_method'],
            'status'                    => (string) $order['status'],
            'payment_status'            => (string) $order['payment_status'],
            'refund_status'             => $order['refund_status'] !== null ? (string) $order['refund_status'] : null,
            'subtotal'                  => (int) $order['subtotal'],
            'shipping_cost'             => (int) $order['shipping_cost'],
            'protective_packaging_fee'  => (int) $order['protective_packaging_fee'],
            'discount_amount'           => (int) ($order['discount_amount'] ?? 0),
            'voucher_code'              => $order['voucher_code'] !== null ? (string) $order['voucher_code'] : null,
            'total_amount'              => (int) $order['total_amount'],
            'total_weight_grams'        => (int) ($order['total_weight_grams'] ?? 0),
            'courier_code'              => $order['courier_code'] !== null ? (string) $order['courier_code'] : null,
            'courier_name'              => $order['courier_name'] !== null ? (string) $order['courier_name'] : null,
            'courier_service'           => $order['courier_service'] !== null ? (string) $order['courier_service'] : null,
            'courier_etd'               => $order['courier_etd'] !== null ? (string) $order['courier_etd'] : null,
            'tracking_number'           => $order['tracking_number'] !== null ? (string) $order['tracking_number'] : null,
            'shipping_address'          => $shippingAddress,
            'handling_notes'            => $order['handling_notes'] !== null ? (string) $order['handling_notes'] : null,
            'snap_token'                => ($order['status'] === 'pending_payment' && $customer === null && $order['snap_token'] !== null)
                ? (string) $order['snap_token']
                : null,
            'snap_redirect_url'         => ($order['status'] === 'pending_payment' && $customer === null && $order['snap_redirect_url'] !== null)
                ? (string) $order['snap_redirect_url']
                : null,
            'payment_type'              => $order['payment_type'] !== null ? (string) $order['payment_type'] : null,
            'expires_at'                => self::toIso8601($order['expires_at'] ?? null),
            'paid_at'                   => self::toIso8601($order['paid_at'] ?? null),
            'shipped_at'                => self::toIso8601($order['shipped_at'] ?? null),
            'completed_at'              => self::toIso8601($order['completed_at'] ?? null),
            'cancelled_at'              => self::toIso8601($order['cancelled_at'] ?? null),
            'cancellation_reason'       => $order['cancellation_reason'] !== null ? (string) $order['cancellation_reason'] : null,
            'cancellation_requested_at' => self::toIso8601($order['cancellation_requested_at'] ?? null),
            'cancellation_reviewed_by'  => ($order['cancellation_reviewed_by'] ?? null) !== null ? (int) $order['cancellation_reviewed_by'] : null,
            'cancellation_reviewed_at'  => self::toIso8601($order['cancellation_reviewed_at'] ?? null),
            'created_at'                => self::toIso8601($order['created_at'] ?? null),
            'updated_at'                => self::toIso8601($order['updated_at'] ?? null),
            'customer'                  => $customer,
            'items'                     => $mappedItems,
        ];
    }

    private static function toIso8601(mixed $value): ?string
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        try {
            $dt = new DateTimeImmutable($value, new DateTimeZone('UTC'));

            return $dt->format(DateTimeImmutable::ATOM);
        } catch (\Throwable) {
            return $value;
        }
    }
}
