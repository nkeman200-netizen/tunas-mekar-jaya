<?php

declare(strict_types=1);

namespace App\Services\Support;

use App\DTO\ReviewDto;
use App\Exceptions\ApiDomainException;
use App\Services\Review\ReviewService;
use CodeIgniter\Database\BaseConnection;
use DateTimeImmutable;
use DateTimeZone;

final class OrderQuerySupport
{
    public const DEFAULT_PAGE     = 1;
    public const MAX_PAGE         = 100000;
    public const DEFAULT_PER_PAGE = 20;
    public const MAX_PER_PAGE     = 50;
    public const MAX_SEARCH_LEN   = 100;

    /**
     * @param array<string, mixed> $query
     * @param list<string>         $allowedTabs
     *
     * @return array{tab: string, page: int, per_page: int, q: string}
     */
    public static function parseListQuery(
        array $query,
        array $allowedTabs,
        string $errorMessage = 'Parameter filter pesanan tidak valid.',
        string $defaultTab = 'all',
    ): array {
        $errors = [];

        $tab = $defaultTab;
        if (array_key_exists('tab', $query) && $query['tab'] !== null) {
            if (! is_string($query['tab'])) {
                $errors['tab'] = 'Parameter tab harus berupa teks.';
            } else {
                $trimmedTab = trim($query['tab']);
                if ($trimmedTab !== '') {
                    $tab = $trimmedTab;
                }
            }
        }
        if (! isset($errors['tab']) && ! in_array($tab, $allowedTabs, true)) {
            $errors['tab'] = 'Parameter tab harus salah satu dari: ' . implode(', ', $allowedTabs) . '.';
        }

        $page    = self::parsePositiveIntParam($query['page'] ?? null, self::DEFAULT_PAGE, 1, self::MAX_PAGE, 'page', $errors);
        $perPage = self::parsePositiveIntParam($query['per_page'] ?? null, self::DEFAULT_PER_PAGE, 1, self::MAX_PER_PAGE, 'per_page', $errors);

        $search = '';
        if (array_key_exists('q', $query) && $query['q'] !== null) {
            if (! is_string($query['q'])) {
                $errors['q'] = 'Kata kunci pencarian harus berupa teks.';
            } else {
                $search = trim($query['q']);
                if (mb_strlen($search, 'UTF-8') > self::MAX_SEARCH_LEN) {
                    $errors['q'] = 'Kata kunci pencarian maksimal 100 karakter.';
                }
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', $errorMessage, 422, $errors);
        }

        return [
            'tab'      => $tab,
            'page'     => $page,
            'per_page' => $perPage,
            'q'        => $search,
        ];
    }

    /**
     * @param object                         $builder
     * @param BaseConnection<object, object> $db
     * @param list<string>                   $likeColumns
     */
    public static function applySearchFilter(
        object $builder,
        BaseConnection $db,
        string $search,
        array $likeColumns,
        string $orderIdColumnRef,
    ): void {
        if ($search === '') {
            return;
        }

        $esc     = $db->likeEscapeChar;
        $escaped = str_replace(
            [$esc, '%', '_'],
            [$esc . $esc, $esc . '%', $esc . '_'],
            $search,
        );
        $likePatternLiteral = $db->escape('%' . $escaped . '%');
        $escapeCharLiteral  = $db->escape($esc);

        $builder->groupStart();
        foreach ($likeColumns as $idx => $column) {
            if ($idx === 0) {
                $builder->like($column, $escaped, 'both', null, false);
            } else {
                $builder->orLike($column, $escaped, 'both', null, false);
            }
        }
        $builder->orWhere(
            "EXISTS (SELECT 1 FROM order_items oi WHERE oi.order_id = {$orderIdColumnRef} AND oi.product_name LIKE {$likePatternLiteral} ESCAPE {$escapeCharLiteral})",
            null,
            false,
        );
        $builder->groupEnd();
    }

    /**
     * @param BaseConnection<object, object> $db
     * @param list<array<string, mixed>>     $orderRows
     *
     * @return array<int, list<array<string, mixed>>>
     */
    public static function loadOrderItemsMap(BaseConnection $db, array $orderRows): array
    {
        if ($orderRows === []) {
            return [];
        }

        $orderIds = array_values(array_unique(array_map(
            static fn (array $r): int => (int) $r['id'],
            $orderRows,
        )));

        $itemRows = $db->table('order_items')
            ->whereIn('order_id', $orderIds)
            ->orderBy('order_id', 'ASC')
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $itemRows = self::attachReviewsToItems($db, $itemRows);

        $map = [];
        foreach ($itemRows as $itemRow) {
            $oid         = (int) $itemRow['order_id'];
            $map[$oid][] = $itemRow;
        }

        return $map;
    }

    /**
     * @param BaseConnection<object, object> $db
     *
     * @return list<array<string, mixed>>
     */
    public static function loadOrderItemsForOrder(BaseConnection $db, int $orderId): array
    {
        $itemRows = $db->table('order_items')
            ->where('order_id', $orderId)
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        return self::attachReviewsToItems($db, $itemRows);
    }

    /**
     * @param BaseConnection<object, object> $db
     * @param list<array<string, mixed>>     $itemRows
     *
     * @return list<array<string, mixed>>
     */
    public static function attachReviewsToItems(BaseConnection $db, array $itemRows): array
    {
        if ($itemRows === []) {
            return [];
        }

        $itemIds = array_values(array_unique(array_filter(
            array_map(static fn (array $r): int => (int) ($r['id'] ?? 0), $itemRows),
            static fn (int $id): bool => $id > 0,
        )));

        if ($itemIds === []) {
            return $itemRows;
        }

        $reviewRows = $db->table('reviews')
            ->whereIn('order_item_id', $itemIds)
            ->get()
            ->getResultArray();

        if ($reviewRows === []) {
            return $itemRows;
        }

        $reviewIds = array_map(static fn (array $r): int => (int) $r['id'], $reviewRows);
        $imgMap    = ReviewService::fetchReviewImagesMap($db, $reviewIds);

        $reviewsByItemId = [];
        foreach ($reviewRows as $rev) {
            $itemId                   = (int) $rev['order_item_id'];
            $reviewsByItemId[$itemId] = ReviewDto::forCustomerOrder($rev, $imgMap[(int) $rev['id']] ?? []);
        }

        foreach ($itemRows as &$row) {
            $id            = (int) ($row['id'] ?? 0);
            $row['review'] = $reviewsByItemId[$id] ?? null;
        }
        unset($row);

        return $itemRows;
    }

    /**
     * @param array<string, mixed> $order
     */
    public static function isExpired(array $order, ?DateTimeImmutable $nowUtc = null): bool
    {
        $raw = $order['expires_at'] ?? null;
        if (! is_string($raw) || trim($raw) === '') {
            return false;
        }

        try {
            $expiresAt = new DateTimeImmutable(trim($raw), new DateTimeZone('UTC'));
        } catch (\Throwable) {
            return false;
        }

        $resolvedNow = $nowUtc !== null
            ? $nowUtc->setTimezone(new DateTimeZone('UTC'))
            : new DateTimeImmutable('now', new DateTimeZone('UTC'));

        return $expiresAt->getTimestamp() <= $resolvedNow->getTimestamp();
    }

    /**
     * Mengekstrak ringkasan pelanggan dari hasil JOIN orders + users untuk Admin/Owner DTO.
     *
     * @param array<string, mixed> $row
     *
     * @return array<string, mixed>|null
     */
    public static function extractCustomerSummary(array $row): ?array
    {
        if (! isset($row['user_id'])) {
            return null;
        }

        return [
            'id'    => (int) $row['user_id'],
            'name'  => ($row['customer_name'] ?? null) !== null ? (string) $row['customer_name'] : 'Pelanggan',
            'email' => ($row['customer_email'] ?? null) !== null ? (string) $row['customer_email'] : '',
            'phone' => ($row['customer_phone'] ?? null) !== null ? (string) $row['customer_phone'] : null,
        ];
    }

    /**
     * @param array<string, string> $errors
     */
    private static function parsePositiveIntParam(
        mixed $raw,
        int $default,
        int $min,
        int $max,
        string $field,
        array &$errors,
    ): int {
        if ($raw === null || $raw === '') {
            return $default;
        }

        if (is_int($raw)) {
            $val = $raw;
        } elseif (is_string($raw) && preg_match('/^\d+$/', trim($raw)) === 1) {
            $val = (int) trim($raw);
        } else {
            $errors[$field] = "Parameter {$field} harus berupa bilangan bulat antara {$min} sampai {$max}.";

            return $default;
        }

        if ($val < $min || $val > $max) {
            $errors[$field] = "Parameter {$field} harus berada pada rentang {$min} sampai {$max}.";

            return $default;
        }

        return $val;
    }
}
