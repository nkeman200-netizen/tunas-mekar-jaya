<?php

declare(strict_types=1);

namespace App\Filters;

use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;
use Throwable;
use WeakMap;

final class RateLimitFilter implements FilterInterface
{
    private const DEFAULT_LIMIT  = 60;
    private const DEFAULT_WINDOW = 60;
    private const DEFAULT_SCOPE  = 'api_v1';

    /** @var WeakMap<RequestInterface, array{limit: int, remaining: int}>|null */
    private static ?WeakMap $requestQuota = null;

    /**
     * @param list<string>|null $arguments [0 => limit, 1 => windowSeconds, 2 => scope]
     */
    public function before(RequestInterface $request, $arguments = null)
    {
        if (! $this->isApiRequest($request)) {
            return null;
        }

        // Biarkan preflight CORS OPTIONS diproses oleh filter CORS tanpa memotong kuota
        if (strtoupper($request->getMethod()) === 'OPTIONS') {
            return null;
        }

        // Lewati bucket global 60/60 hanya untuk POST webhook Midtrans agar bucket route terisolasi (120/60) yang berlaku
        if (
            ($arguments === null || $arguments === [])
            && strtoupper($request->getMethod()) === 'POST'
            && $this->normalizedPath($request) === 'api/v1/webhooks/midtrans'
        ) {
            return null;
        }

        $limit  = isset($arguments[0]) && is_numeric($arguments[0]) ? max(1, (int) $arguments[0]) : self::DEFAULT_LIMIT;
        $window = isset($arguments[1]) && is_numeric($arguments[1]) ? max(1, (int) $arguments[1]) : self::DEFAULT_WINDOW;
        $scope  = isset($arguments[2]) && $arguments[2] !== '' ? (string) $arguments[2] : self::DEFAULT_SCOPE;

        $ip = $request->getIPAddress();
        if ($ip === '' || $ip === '0.0.0.0') {
            $ip = (string) ($_SERVER['REMOTE_ADDR'] ?? '127.0.0.1');
        }

        // Hash SHA-256 mencegah crash karakter ':' pada IPv6 '::1' di FileHandler Windows
        $cacheKey  = 'rl_' . hash('sha256', $ip . '|' . $scope);
        $now       = time();
        $remaining = max(0, $limit - 1);
        $quotaMap  = self::quotaMap();

        try {
            $cache  = Services::cache();
            $record = $cache->get($cacheKey);

            if (! is_array($record) || ! isset($record['count'], $record['reset_at']) || (int) $record['reset_at'] <= $now) {
                $record = [
                    'count'    => 1,
                    'reset_at' => $now + $window,
                ];
                $cache->save($cacheKey, $record, $window);
                $remaining = max(0, $limit - 1);
                $this->recordTightestQuota($quotaMap, $request, $limit, $remaining);

                return null;
            }

            $currentCount = (int) $record['count'];
            $resetAt      = (int) $record['reset_at'];
            $ttlRemaining = max(1, $resetAt - $now);

            if ($currentCount >= $limit) {
                $this->recordTightestQuota($quotaMap, $request, $limit, 0);

                // Non-shared response mencegah kebocoran header 429 ke request berikutnya di FeatureTestTrait
                return Services::response(null, false)
                    ->setStatusCode(429)
                    ->setHeader('Retry-After', (string) $ttlRemaining)
                    ->setHeader('X-RateLimit-Limit', (string) $limit)
                    ->setHeader('X-RateLimit-Remaining', '0')
                    ->setJSON([
                        'status'  => 'error',
                        'code'    => 'RATE_LIMIT_EXCEEDED',
                        'message' => "Terlalu banyak permintaan. Silakan coba lagi dalam {$ttlRemaining} detik.",
                        'errors'  => null,
                    ]);
            }

            $record['count'] = $currentCount + 1;
            $cache->save($cacheKey, $record, $ttlRemaining);
            $remaining = max(0, $limit - $record['count']);
        } catch (Throwable $e) {
            log_message('error', 'RateLimitFilter cache error: {message}', [
                'message' => $e->getMessage(),
            ]);
        }

        $this->recordTightestQuota($quotaMap, $request, $limit, $remaining);

        return null;
    }

    /**
     * @param list<string>|null $arguments
     */
    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
        if (! $this->isApiRequest($request) || strtoupper($request->getMethod()) === 'OPTIONS') {
            return $response;
        }

        // Lindungi header 429 (dari before() maupun per-email login throttle) agar tidak tertimpa menjadi 60/60
        if ($response->getStatusCode() === 429) {
            return $response;
        }

        $quotaMap = self::quotaMap();
        $quota    = $quotaMap[$request] ?? [
            'limit'     => self::DEFAULT_LIMIT,
            'remaining' => self::DEFAULT_LIMIT,
        ];

        return $response
            ->setHeader('X-RateLimit-Limit', (string) $quota['limit'])
            ->setHeader('X-RateLimit-Remaining', (string) $quota['remaining']);
    }

    /**
     * Menyimpan bucket terketat (remaining terkecil, lalu limit terkecil) pada WeakMap multi-bucket (Keputusan 2B).
     *
     * @param WeakMap<RequestInterface, array{limit: int, remaining: int}> $quotaMap
     */
    private function recordTightestQuota(WeakMap $quotaMap, RequestInterface $request, int $limit, int $remaining): void
    {
        if (! isset($quotaMap[$request])) {
            $quotaMap[$request] = ['limit' => $limit, 'remaining' => $remaining];

            return;
        }

        $existing = $quotaMap[$request];
        if (
            $remaining < $existing['remaining']
            || ($remaining === $existing['remaining'] && $limit < $existing['limit'])
        ) {
            $quotaMap[$request] = ['limit' => $limit, 'remaining' => $remaining];
        }
    }

    private function isApiRequest(RequestInterface $request): bool
    {
        return str_starts_with($this->normalizedPath($request), 'api/');
    }

    private function normalizedPath(RequestInterface $request): string
    {
        return preg_replace('#^index\.php/#', '', ltrim($request->getUri()->getPath(), '/')) ?? '';
    }

    /**
     * @return WeakMap<RequestInterface, array{limit: int, remaining: int}>
     */
    private static function quotaMap(): WeakMap
    {
        if (self::$requestQuota === null) {
            /** @var WeakMap<RequestInterface, array{limit: int, remaining: int}> $map */
            $map                = new WeakMap();
            self::$requestQuota = $map;
        }

        return self::$requestQuota;
    }
}
