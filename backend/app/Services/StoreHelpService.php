<?php

declare(strict_types=1);

namespace App\Services;

use App\Exceptions\ApiDomainException;
use CodeIgniter\Database\BaseConnection;

final class StoreHelpService
{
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
     * @return array{
     *     store_name: string,
     *     whatsapp_number: string,
     *     whatsapp_url: string,
     *     store_address: string
     * }
     */
    public function getPublicHelp(): array
    {
        $row = $this->db->table('store_settings')
            ->select('store_name, whatsapp_number, store_address')
            ->where('id', 1)
            ->get()
            ->getRowArray();

        if (! is_array($row)) {
            throw new ApiDomainException(
                'SERVICE_UNAVAILABLE',
                'Informasi bantuan toko belum tersedia.',
                503,
            );
        }

        $normalizedWhatsapp = $this->normalizeWhatsappNumber((string) ($row['whatsapp_number'] ?? ''));
        if ($normalizedWhatsapp === null) {
            throw new ApiDomainException(
                'SERVICE_UNAVAILABLE',
                'Nomor WhatsApp bantuan toko belum terkonfigurasi dengan valid.',
                503,
            );
        }

        return [
            'store_name'      => (string) ($row['store_name'] ?? ''),
            'whatsapp_number' => $normalizedWhatsapp,
            'whatsapp_url'    => 'https://wa.me/' . $normalizedWhatsapp,
            'store_address'   => (string) ($row['store_address'] ?? ''),
        ];
    }

    private function normalizeWhatsappNumber(string $raw): ?string
    {
        $digits = preg_replace('/\D+/', '', $raw) ?? '';
        if ($digits === '') {
            return null;
        }

        if (str_starts_with($digits, '0')) {
            $digits = '62' . substr($digits, 1);
        } elseif (str_starts_with($digits, '8')) {
            $digits = '62' . $digits;
        }

        if (strlen($digits) < 8) {
            return null;
        }

        return $digits;
    }
}
