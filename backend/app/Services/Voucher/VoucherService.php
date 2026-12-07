<?php

declare(strict_types=1);

namespace App\Services\Voucher;

use App\DTO\VoucherDto;
use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\Exceptions\DatabaseException;
use DateTimeImmutable;
use DateTimeZone;
use Throwable;

final class VoucherService
{
    public const CODE_REGEX       = '/^[A-Z0-9_-]{3,40}$/';
    public const MAX_QUOTA        = 1000000;
    public const MAX_AMOUNT_IDR   = 1000000000;
    public const MIN_FIXED_IDR    = 1000;
    public const MAX_PER_PAGE     = 50;
    public const DEFAULT_PER_PAGE = 20;

    /** @var BaseConnection<object, object> */
    private BaseConnection $db;

    /**
     * @param BaseConnection<object, object>|null $db
     */
    public function __construct(?BaseConnection $db = null)
    {
        /** @var BaseConnection<object, object> $conn */
        $conn     = $db ?? db_connect();
        $this->db = $conn;
    }

    /**
     * @param array<string, mixed> $filters
     *
     * @return array{items: list<array<string, mixed>>, page: int, per_page: int, total: int}
     */
    public function listOwnerVouchers(array $filters, ?DateTimeImmutable $nowUtc = null): array
    {
        $now    = $nowUtc ?? new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $now->format('Y-m-d H:i:s');
        $errors = [];

        $rawPage = $filters['page'] ?? 1;
        if ($rawPage === '' || $rawPage === null) {
            $rawPage = 1;
        }
        $rawPerPage = $filters['per_page'] ?? self::DEFAULT_PER_PAGE;
        if ($rawPerPage === '' || $rawPerPage === null) {
            $rawPerPage = self::DEFAULT_PER_PAGE;
        }

        $page    = $this->parsePositiveInt($rawPage, 'page', 100000, $errors) ?? 1;
        $perPage = $this->parsePositiveInt($rawPerPage, 'per_page', self::MAX_PER_PAGE, $errors)
            ?? self::DEFAULT_PER_PAGE;

        $rawStatus = $filters['status'] ?? 'all';
        $status    = 'all';
        if ($rawStatus !== null) {
            if (! is_string($rawStatus)) {
                $errors['status'] = 'Parameter status harus berupa teks.';
            } else {
                $trimmedStatus = strtolower(trim($rawStatus));
                $status        = $trimmedStatus === '' ? 'all' : $trimmedStatus;
                if (! in_array($status, ['all', 'active', 'inactive', 'expired'], true)) {
                    $errors['status'] = 'Status filter harus salah satu dari: all, active, inactive, expired.';
                }
            }
        }

        $rawQ = $filters['q'] ?? '';
        $q    = '';
        if ($rawQ !== null) {
            if (! is_string($rawQ)) {
                $errors['q'] = 'Parameter pencarian q harus berupa teks.';
            } else {
                $q = trim($rawQ);
                if (mb_strlen($q, 'UTF-8') > 100) {
                    $errors['q'] = 'Kata kunci pencarian maksimal 100 karakter.';
                }
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Parameter daftar voucher tidak valid.', 422, $errors);
        }

        $builder = $this->db->table('vouchers v');

        if ($status === 'expired') {
            $builder->where('v.expires_at <=', $nowSql);
        } elseif ($status === 'active') {
            $builder->where('v.is_active', 1)->where('v.expires_at >', $nowSql);
        } elseif ($status === 'inactive') {
            $builder->where('v.is_active', 0)->where('v.expires_at >', $nowSql);
        }

        if ($q !== '') {
            $esc                = $this->db->likeEscapeChar;
            $escaped            = str_replace([$esc, '%', '_'], [$esc . $esc, $esc . '%', $esc . '_'], $q);
            $likePatternLiteral = $this->db->escape('%' . $escaped . '%');
            $escapeCharLiteral  = $this->db->escape($esc);
            $builder->where(
                "(v.code LIKE {$likePatternLiteral} ESCAPE {$escapeCharLiteral} OR v.name LIKE {$likePatternLiteral} ESCAPE {$escapeCharLiteral})",
                null,
                false,
            );
        }

        $total = $builder->countAllResults(false);
        $rows  = $builder
            ->orderBy('v.created_at', 'DESC')
            ->orderBy('v.id', 'DESC')
            ->limit($perPage, ($page - 1) * $perPage)
            ->get()
            ->getResultArray();

        $items = array_map(
            static fn (array $row): array => VoucherDto::forOwner($row, $now),
            $rows,
        );

        return [
            'items'    => $items,
            'page'     => $page,
            'per_page' => $perPage,
            'total'    => $total,
        ];
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function createVoucher(int $ownerId, array $payload): array
    {
        $clean  = $this->validateOwnerPayload($payload);
        $now    = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $now->format('Y-m-d H:i:s');

        $existing = $this->db->table('vouchers')
            ->select('id')
            ->where('code', $clean['code'])
            ->get()
            ->getRowArray();

        if (is_array($existing)) {
            throw new ApiDomainException(
                'VOUCHER_CODE_EXISTS',
                "Kode voucher '{$clean['code']}' sudah terdaftar.",
                409,
                ['code' => "Kode voucher '{$clean['code']}' sudah digunakan."],
            );
        }

        $insertData = [
            'code'                => $clean['code'],
            'name'                => $clean['name'],
            'description'         => $clean['description'],
            'discount_type'       => $clean['discount_type'],
            'discount_value'      => $clean['discount_value'],
            'max_discount_amount' => $clean['max_discount_amount'],
            'min_purchase'        => $clean['min_purchase'],
            'quota'               => $clean['quota'],
            'used_count'          => 0,
            'starts_at'           => $clean['starts_at_sql'],
            'expires_at'          => $clean['expires_at_sql'],
            'is_active'           => $clean['is_active'] ? 1 : 0,
            'created_by'          => $ownerId,
            'created_at'          => $nowSql,
            'updated_at'          => $nowSql,
        ];

        try {
            $this->db->table('vouchers')->insert($insertData);
        } catch (DatabaseException $e) {
            if ($this->isDuplicateKeyError($e)) {
                throw new ApiDomainException(
                    'VOUCHER_CODE_EXISTS',
                    "Kode voucher '{$clean['code']}' sudah digunakan.",
                    409,
                    ['code' => "Kode voucher '{$clean['code']}' sudah digunakan."],
                );
            }
            throw $e;
        }

        $newId = (int) $this->db->insertID();
        $row   = $this->db->table('vouchers')->where('id', $newId)->get()->getRowArray();
        if (! is_array($row)) {
            throw new ApiDomainException('VOUCHER_CREATE_FAILED', 'Gagal membaca data voucher baru.', 500);
        }

        return VoucherDto::forOwner($row, $now);
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array<string, mixed>
     */
    public function updateVoucher(int $voucherId, array $payload): array
    {
        $clean  = $this->validateOwnerPayload($payload);
        $now    = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $now->format('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $locked = $this->db->query(
                'SELECT * FROM vouchers WHERE id = ? FOR UPDATE',
                [$voucherId],
            )->getRowArray();

            if (! is_array($locked)) {
                throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Voucher tidak ditemukan.', 404);
            }

            $usedCount = (int) $locked['used_count'];
            if ($clean['quota'] < $usedCount) {
                throw new ApiDomainException(
                    'VALIDATION_ERROR',
                    "Kuota voucher tidak boleh lebih kecil dari jumlah yang sudah digunakan ({$usedCount}).",
                    422,
                    ['quota' => "Kuota minimal adalah {$usedCount} (sesuai jumlah yang sudah terpakai)."],
                );
            }

            if ($clean['code'] !== (string) $locked['code']) {
                $usedInOrders = $this->db->table('orders')
                    ->select('id')
                    ->where('voucher_id', $voucherId)
                    ->limit(1)
                    ->get()
                    ->getRowArray();

                if ($usedCount > 0 || is_array($usedInOrders)) {
                    throw new ApiDomainException(
                        'VOUCHER_CODE_IMMUTABLE',
                        'Kode voucher tidak dapat diubah karena sudah pernah digunakan dalam transaksi.',
                        409,
                        ['code' => 'Kode voucher yang sudah pernah dipakai pada pesanan bersifat permanen.'],
                    );
                }

                $duplicate = $this->db->table('vouchers')
                    ->select('id')
                    ->where('code', $clean['code'])
                    ->where('id <>', $voucherId)
                    ->get()
                    ->getRowArray();

                if (is_array($duplicate)) {
                    throw new ApiDomainException(
                        'VOUCHER_CODE_EXISTS',
                        "Kode voucher '{$clean['code']}' sudah terdaftar.",
                        409,
                        ['code' => "Kode voucher '{$clean['code']}' sudah digunakan."],
                    );
                }
            }

            $updateData = [
                'code'                => $clean['code'],
                'name'                => $clean['name'],
                'description'         => $clean['description'],
                'discount_type'       => $clean['discount_type'],
                'discount_value'      => $clean['discount_value'],
                'max_discount_amount' => $clean['max_discount_amount'],
                'min_purchase'        => $clean['min_purchase'],
                'quota'               => $clean['quota'],
                'starts_at'           => $clean['starts_at_sql'],
                'expires_at'          => $clean['expires_at_sql'],
                'is_active'           => $clean['is_active'] ? 1 : 0,
                'updated_at'          => $nowSql,
            ];

            $this->db->table('vouchers')->where('id', $voucherId)->update($updateData);

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();
                throw new ApiDomainException('VOUCHER_UPDATE_FAILED', 'Gagal memperbarui voucher.', 500);
            }

            $fresh = $this->db->table('vouchers')->where('id', $voucherId)->get()->getRowArray();
            $this->db->transCommit();

            if (! is_array($fresh)) {
                throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Voucher tidak ditemukan.', 404);
            }

            return VoucherDto::forOwner($fresh, $now);
        } catch (ApiDomainException $e) {
            $this->db->transRollback();
            throw $e;
        } catch (DatabaseException $e) {
            $this->db->transRollback();
            if ($this->isDuplicateKeyError($e)) {
                throw new ApiDomainException(
                    'VOUCHER_CODE_EXISTS',
                    "Kode voucher '{$clean['code']}' sudah digunakan.",
                    409,
                    ['code' => "Kode voucher '{$clean['code']}' sudah digunakan."],
                );
            }
            throw $e;
        } catch (Throwable $e) {
            $this->db->transRollback();
            throw $e;
        }
    }

    /**
     * @return array<string, mixed>
     */
    public function toggleVoucher(int $voucherId, ?bool $targetActive = null): array
    {
        $now    = new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $now->format('Y-m-d H:i:s');

        $this->db->resetTransStatus();
        $this->db->transBegin();

        try {
            $locked = $this->db->query(
                'SELECT * FROM vouchers WHERE id = ? FOR UPDATE',
                [$voucherId],
            )->getRowArray();

            if (! is_array($locked)) {
                throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Voucher tidak ditemukan.', 404);
            }

            $current   = (int) $locked['is_active'] === 1;
            $nextState = $targetActive ?? ! $current;

            $this->db->table('vouchers')->where('id', $voucherId)->update([
                'is_active'  => $nextState ? 1 : 0,
                'updated_at' => $nowSql,
            ]);

            if ($this->db->transStatus() === false) {
                $this->db->transRollback();
                throw new ApiDomainException('VOUCHER_TOGGLE_FAILED', 'Gagal mengubah status voucher.', 500);
            }

            $fresh = $this->db->table('vouchers')->where('id', $voucherId)->get()->getRowArray();
            $this->db->transCommit();

            if (! is_array($fresh)) {
                throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Voucher tidak ditemukan.', 404);
            }

            return VoucherDto::forOwner($fresh, $now);
        } catch (Throwable $e) {
            $this->db->transRollback();
            throw $e;
        }
    }

    /**
     * Validasi preview non-locking pada Checkout 1 layar.
     *
     * @return array<string, mixed>
     */
    public function validateForCheckout(
        string $rawCode,
        int $subtotal,
        int $otherCharges = 0,
        ?DateTimeImmutable $nowUtc = null,
    ): array {
        $code = $this->normalizeAndValidateCode($rawCode);
        if ($subtotal < 1 || $subtotal > self::MAX_AMOUNT_IDR || $otherCharges < 0 || $otherCharges > self::MAX_AMOUNT_IDR * 2) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Subtotal atau biaya tambahan berada di luar rentang yang diizinkan.',
                422,
                ['subtotal' => 'Subtotal produk wajib bilangan bulat Rp 1 hingga Rp 1.000.000.000.'],
            );
        }

        $now = $nowUtc ?? new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $row = $this->db->table('vouchers')->where('code', $code)->get()->getRowArray();
        if (! is_array($row)) {
            throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Kode voucher tidak ditemukan.', 404);
        }

        $this->assertVoucherUsable($row, $subtotal, $now);

        $discountAmount = $this->calculateDiscount($row, $subtotal, $otherCharges);
        $totalBefore    = $subtotal + $otherCharges;

        return [
            'valid'                          => true,
            'voucher'                        => VoucherDto::forCustomerValidation($row),
            'subtotal'                       => $subtotal,
            'discount_amount'                => $discountAmount,
            'estimated_total_before_discount' => $totalBefore,
            'estimated_total_after_discount' => $totalBefore - $discountAmount,
        ];
    }

    /**
     * Mengunci dan mengonsumsi 1 kuota voucher secara atomik di dalam transaksi DB CheckoutService.
     *
     * @return array{voucher_id: int, code: string, discount_amount: int}
     */
    public function reserveVoucherForLockedOrder(
        string $rawCode,
        int $subtotal,
        int $otherCharges = 0,
        ?DateTimeImmutable $nowUtc = null,
    ): array {
        $code   = $this->normalizeAndValidateCode($rawCode);
        $now    = $nowUtc ?? new DateTimeImmutable('now', new DateTimeZone('UTC'));
        $nowSql = $now->format('Y-m-d H:i:s');

        $locked = $this->db->query(
            'SELECT * FROM vouchers WHERE code = ? FOR UPDATE',
            [$code],
        )->getRowArray();

        if (! is_array($locked)) {
            throw new ApiDomainException('VOUCHER_NOT_FOUND', 'Kode voucher tidak ditemukan.', 404);
        }

        $this->assertVoucherUsable($locked, $subtotal, $now);

        $voucherId = (int) $locked['id'];
        $this->db->query(
            'UPDATE vouchers SET used_count = used_count + 1, updated_at = ? WHERE id = ? AND used_count < quota',
            [$nowSql, $voucherId],
        );
        if ($this->db->affectedRows() !== 1) {
            throw new ApiDomainException(
                'VOUCHER_QUOTA_EXHAUSTED',
                'Kuota voucher ini sudah habis.',
                409,
            );
        }

        $discountAmount = $this->calculateDiscount($locked, $subtotal, $otherCharges);

        return [
            'voucher_id'      => $voucherId,
            'code'            => (string) $locked['code'],
            'discount_amount' => $discountAmount,
        ];
    }

    /**
     * Menghitung diskon integer eksak (tanpa error presisi float IEEE-754) dan menjaga `total_amount >= 1`.
     *
     * @param array<string, mixed> $voucherRow
     */
    public function calculateDiscount(array $voucherRow, int $subtotal, int $otherCharges = 0): int
    {
        if ($subtotal <= 0) {
            return 0;
        }

        $type  = (string) ($voucherRow['discount_type'] ?? 'fixed');
        $value = max(0, (int) ($voucherRow['discount_value'] ?? 0));

        if ($type === 'percentage') {
            $clampedPct  = min(100, $value);
            $rawDiscount = intdiv($subtotal * $clampedPct, 100);
            $maxCap      = ($voucherRow['max_discount_amount'] ?? null) !== null
                ? max(0, (int) $voucherRow['max_discount_amount'])
                : null;
            if ($maxCap !== null) {
                $rawDiscount = min($rawDiscount, $maxCap);
            }
        } else {
            $rawDiscount = $value;
        }

        $cappedSubtotal = min($rawDiscount, $subtotal);
        $totalBefore    = $subtotal + max(0, $otherCharges);
        $maxMidtransCut = max(0, $totalBefore - 1);

        return max(0, min($cappedSubtotal, $maxMidtransCut));
    }

    public function normalizeAndValidateCode(string $rawCode): string
    {
        $normalized = strtoupper(trim($rawCode));
        if (preg_match(self::CODE_REGEX, $normalized) !== 1) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Format kode voucher harus 3-40 karakter (huruf, angka, tanda hubung -, atau garis bawah _).',
                422,
                ['code' => 'Format kode voucher tidak valid atau mengandung spasi/pemisah ganda.'],
            );
        }

        return $normalized;
    }

    /**
     * @param array<string, mixed> $row
     */
    private function assertVoucherUsable(array $row, int $subtotal, DateTimeImmutable $nowUtc): void
    {
        if ((int) ($row['is_active'] ?? 0) !== 1) {
            throw new ApiDomainException('VOUCHER_INACTIVE', 'Voucher sedang dinonaktifkan oleh toko.', 422);
        }

        $startsAt  = new DateTimeImmutable((string) $row['starts_at'], new DateTimeZone('UTC'));
        $expiresAt = new DateTimeImmutable((string) $row['expires_at'], new DateTimeZone('UTC'));

        if ($nowUtc < $startsAt) {
            throw new ApiDomainException('VOUCHER_NOT_STARTED', 'Periode promo voucher ini belum dimulai.', 422);
        }
        if ($nowUtc >= $expiresAt) {
            throw new ApiDomainException('VOUCHER_EXPIRED', 'Masa berlaku kode voucher sudah berakhir.', 422);
        }

        if ((int) $row['used_count'] >= (int) $row['quota']) {
            throw new ApiDomainException('VOUCHER_QUOTA_EXHAUSTED', 'Kuota pemakaian voucher sudah habis.', 409);
        }

        $minPurchase = (int) ($row['min_purchase'] ?? 0);
        if ($subtotal < $minPurchase) {
            $formattedMin = number_format($minPurchase, 0, ',', '.');
            throw new ApiDomainException(
                'VOUCHER_MIN_PURCHASE_NOT_MET',
                "Minimal belanja produk Rp {$formattedMin} untuk menggunakan voucher ini.",
                422,
            );
        }
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{
     *   code: string,
     *   name: string,
     *   description: ?string,
     *   discount_type: string,
     *   discount_value: int,
     *   max_discount_amount: ?int,
     *   min_purchase: int,
     *   quota: int,
     *   starts_at_sql: string,
     *   expires_at_sql: string,
     *   is_active: bool
     * }
     */
    private function validateOwnerPayload(array $payload): array
    {
        $errors = [];

        $rawCode = $payload['code'] ?? null;
        $code    = '';
        if (! is_string($rawCode) || preg_match(self::CODE_REGEX, strtoupper(trim($rawCode))) !== 1) {
            $errors['code'] = 'Kode voucher wajib 3-40 karakter alfanumerik, _, atau -.';
        } else {
            $code = strtoupper(trim($rawCode));
        }

        $rawName = $payload['name'] ?? null;
        $name    = '';
        if (! is_string($rawName)) {
            $errors['name'] = 'Nama promo voucher wajib diisi.';
        } else {
            $name    = trim(preg_replace('/\s+/u', ' ', $rawName) ?? '');
            $nameLen = mb_strlen($name, 'UTF-8');
            if ($nameLen < 3 || $nameLen > 120) {
                $errors['name'] = 'Nama voucher harus antara 3 hingga 120 karakter.';
            }
        }

        $description = null;
        if (array_key_exists('description', $payload) && $payload['description'] !== null) {
            if (! is_string($payload['description'])) {
                $errors['description'] = 'Deskripsi voucher harus berupa teks atau null.';
            } else {
                $descTrim = trim($payload['description']);
                if ($descTrim !== '') {
                    if (mb_strlen($descTrim, 'UTF-8') > 255) {
                        $errors['description'] = 'Deskripsi voucher maksimal 255 karakter.';
                    } else {
                        $description = $descTrim;
                    }
                }
            }
        }

        $rawType = $payload['discount_type'] ?? null;
        $type    = is_string($rawType) ? strtolower(trim($rawType)) : '';
        if (! in_array($type, ['fixed', 'percentage'], true)) {
            $errors['discount_type'] = 'Tipe diskon wajib bernilai fixed atau percentage.';
        }

        $rawValue = $payload['discount_value'] ?? null;
        $value    = 0;
        if (! is_int($rawValue)) {
            $errors['discount_value'] = 'Nilai diskon wajib berupa bilangan bulat.';
        } elseif ($type === 'percentage') {
            if ($rawValue < 1 || $rawValue > 100) {
                $errors['discount_value'] = 'Diskon persentase harus antara 1 sampai 100.';
            } else {
                $value = $rawValue;
            }
        } elseif ($type === 'fixed') {
            if ($rawValue < self::MIN_FIXED_IDR || $rawValue > self::MAX_AMOUNT_IDR) {
                $errors['discount_value'] = 'Diskon nominal tetap minimal Rp 1.000.';
            } else {
                $value = $rawValue;
            }
        }

        $maxDiscount = null;
        if (array_key_exists('max_discount_amount', $payload) && $payload['max_discount_amount'] !== null) {
            if ($type === 'fixed') {
                $errors['max_discount_amount'] = 'Diskon nominal tetap tidak mendukung batas maksimal potongan.';
            } elseif (! is_int($payload['max_discount_amount'])
                || $payload['max_discount_amount'] < self::MIN_FIXED_IDR
                || $payload['max_discount_amount'] > self::MAX_AMOUNT_IDR
            ) {
                $errors['max_discount_amount'] = 'Maksimal potongan harus bilangan bulat minimal Rp 1.000.';
            } else {
                $maxDiscount = $payload['max_discount_amount'];
            }
        }

        $rawMin      = $payload['min_purchase'] ?? 0;
        $minPurchase = 0;
        if (! is_int($rawMin) || $rawMin < 0 || $rawMin > self::MAX_AMOUNT_IDR) {
            $errors['min_purchase'] = 'Minimal belanja harus bilangan bulat 0 hingga Rp 1.000.000.000.';
        } else {
            $minPurchase = $rawMin;
        }

        $rawQuota = $payload['quota'] ?? null;
        $quota    = 0;
        if (! is_int($rawQuota) || $rawQuota < 1 || $rawQuota > self::MAX_QUOTA) {
            $errors['quota'] = 'Kuota voucher wajib bilangan bulat antara 1 hingga 1.000.000.';
        } else {
            $quota = $rawQuota;
        }

        $startsAt  = $this->parseStrictUtcDateTime($payload['starts_at'] ?? null, 'starts_at', $errors);
        $expiresAt = $this->parseStrictUtcDateTime($payload['expires_at'] ?? null, 'expires_at', $errors);
        if ($startsAt !== null && $expiresAt !== null && $expiresAt <= $startsAt) {
            $errors['expires_at'] = 'Waktu berakhir voucher harus lebih besar daripada waktu mulai.';
        }

        $isActive = true;
        if (array_key_exists('is_active', $payload)) {
            if (! is_bool($payload['is_active'])) {
                $errors['is_active'] = 'Field is_active wajib berupa boolean.';
            } else {
                $isActive = $payload['is_active'];
            }
        }

        if ($errors !== []) {
            throw new ApiDomainException('VALIDATION_ERROR', 'Data voucher tidak valid.', 422, $errors);
        }

        return [
            'code'                => $code,
            'name'                => $name,
            'description'         => $description,
            'discount_type'       => $type,
            'discount_value'      => $value,
            'max_discount_amount' => $maxDiscount,
            'min_purchase'        => $minPurchase,
            'quota'               => $quota,
            'starts_at_sql'       => $startsAt->format('Y-m-d H:i:s'),
            'expires_at_sql'      => $expiresAt->format('Y-m-d H:i:s'),
            'is_active'           => $isActive,
        ];
    }

    /**
     * @param array<string, string> $errors
     */
    private function parseStrictUtcDateTime(mixed $raw, string $field, array &$errors): ?DateTimeImmutable
    {
        if (! is_string($raw) || trim($raw) === '') {
            $errors[$field] = "Field {$field} wajib berupa tanggal-waktu ISO-8601 yang valid.";

            return null;
        }

        $trimmed = trim($raw);
        if (preg_match('/^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/', $trimmed) !== 1) {
            $errors[$field] = "Field {$field} wajib berformat ISO-8601 dengan zona waktu (mis. 2026-12-08T00:00:00Z).";

            return null;
        }

        try {
            $dt         = new DateTimeImmutable($trimmed);
            $lastErrors = DateTimeImmutable::getLastErrors();
            if (is_array($lastErrors) && ($lastErrors['warning_count'] > 0 || $lastErrors['error_count'] > 0)) {
                $errors[$field] = "Tanggal pada field {$field} tidak valid secara kalender.";

                return null;
            }

            return $dt->setTimezone(new DateTimeZone('UTC'));
        } catch (\Throwable) {
            $errors[$field] = "Field {$field} tidak valid.";

            return null;
        }
    }

    /**
     * @param array<string, string> $errors
     */
    private function parsePositiveInt(mixed $raw, string $field, int $max, array &$errors): ?int
    {
        if (is_int($raw)) {
            $val = $raw;
        } elseif (is_string($raw) && preg_match('/^\d+$/', trim($raw)) === 1) {
            $val = (int) trim($raw);
        } else {
            $errors[$field] = "Parameter {$field} harus berupa bilangan bulat positif.";

            return null;
        }

        if ($val < 1 || $val > $max) {
            $errors[$field] = "Parameter {$field} harus berada di rentang 1..{$max}.";

            return null;
        }

        return $val;
    }

    private function isDuplicateKeyError(DatabaseException $e): bool
    {
        $code = (int) $e->getCode();
        $msg  = strtolower($e->getMessage());

        return $code === 1062 || str_contains($msg, 'duplicate entry');
    }
}
