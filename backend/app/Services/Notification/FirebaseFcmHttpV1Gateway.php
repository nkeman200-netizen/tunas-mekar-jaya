<?php

declare(strict_types=1);

namespace App\Services\Notification;

use CodeIgniter\Cache\CacheInterface;
use CodeIgniter\HTTP\CURLRequest;
use Config\Services;
use RuntimeException;
use Throwable;

final class FirebaseFcmHttpV1Gateway implements FcmGatewayInterface
{
    private const GOOGLE_OAUTH_TOKEN_URL = 'https://oauth2.googleapis.com/token';
    private const FCM_SEND_BASE_URL      = 'https://fcm.googleapis.com/v1/projects';
    private const FCM_SCOPE              = 'https://www.googleapis.com/auth/firebase.messaging';
    private const CACHE_TTL_SECONDS      = 3000; // 50 menit (Google token berlaku 60 menit)

    private string $projectId;
    private string $credentialsPath;
    private ?CURLRequest $httpClient;
    private CacheInterface $cache;

    public function __construct(
        ?string $projectId = null,
        ?string $credentialsPath = null,
        ?CURLRequest $httpClient = null,
        ?CacheInterface $cache = null,
    ) {
        $this->projectId       = trim($projectId ?? (string) env('FCM_PROJECT_ID', ''));
        $this->credentialsPath = trim($credentialsPath ?? (string) env('FCM_CREDENTIALS_PATH', ''));
        $this->httpClient      = $httpClient;
        $this->cache           = $cache ?? Services::cache();
    }

    public function sendToToken(string $token, string $title, string $body, array $data = []): void
    {
        $cleanToken = trim($token);
        if ($cleanToken === '' || preg_match('/^\S{32,512}$/', $cleanToken) !== 1) {
            throw new FcmGatewayException('Format device token FCM tidak valid.', 400, 'INVALID_ARGUMENT');
        }

        $credentials = $this->loadCredentials();
        $projectId   = $this->projectId !== '' ? $this->projectId : $credentials['project_id'];
        if ($projectId === '' || preg_match('/^[a-zA-Z0-9-]+$/', $projectId) !== 1) {
            throw new FcmGatewayException('FCM_PROJECT_ID belum terkonfigurasi dengan benar.', 500, 'MISCONFIGURED');
        }

        $stringData = [];
        foreach ($data as $key => $value) {
            if ($value === null) {
                continue;
            }
            $stringData[(string) $key] = is_bool($value) ? ($value ? '1' : '0') : (string) $value;
        }

        $messagePayload = [
            'token'        => $cleanToken,
            'notification' => [
                'title' => $title,
                'body'  => $body,
            ],
        ];
        if ($stringData !== []) {
            $messagePayload['data'] = $stringData;
        }

        $payload = [
            'message' => $messagePayload,
        ];

        $url         = self::FCM_SEND_BASE_URL . '/' . $projectId . '/messages:send';
        $accessToken = $this->getAccessToken($credentials, false);
        $result      = $this->postFcmMessage($url, $accessToken, $payload);

        // Retry 1x jika access token ditolak 401 (mis. clock skew / revoked prematurely)
        if ($result['status'] === 401) {
            $accessToken = $this->getAccessToken($credentials, true);
            $result      = $this->postFcmMessage($url, $accessToken, $payload);
        }

        if ($result['status'] < 200 || $result['status'] >= 300) {
            $errorCode = $this->extractFcmErrorCode($result['decoded']);

            throw new FcmGatewayException(
                "Pengiriman notifikasi FCM gagal (HTTP {$result['status']}, code={$errorCode}).",
                $result['status'],
                $errorCode,
            );
        }
    }

    /**
     * @return array{project_id: string, client_email: string, private_key: string}
     */
    private function loadCredentials(): array
    {
        if ($this->credentialsPath === '') {
            throw new FcmGatewayException('FCM_CREDENTIALS_PATH belum dikonfigurasi.', 500, 'MISCONFIGURED');
        }

        $candidate = $this->resolveSafePath($this->credentialsPath);
        if (! is_file($candidate) || ! is_readable($candidate)) {
            throw new FcmGatewayException('Berkas kredensial Firebase service account tidak ditemukan.', 500, 'MISCONFIGURED');
        }

        $raw = file_get_contents($candidate);
        if ($raw === false) {
            throw new FcmGatewayException('Gagal membaca berkas kredensial Firebase service account.', 500, 'MISCONFIGURED');
        }

        $decoded = json_decode($raw, true);
        if (
            ! is_array($decoded)
            || ! is_string($decoded['client_email'] ?? null)
            || trim($decoded['client_email']) === ''
            || ! is_string($decoded['private_key'] ?? null)
            || trim($decoded['private_key']) === ''
        ) {
            throw new FcmGatewayException('Struktur kredensial Firebase service account tidak valid.', 500, 'MISCONFIGURED');
        }

        return [
            'project_id'   => trim((string) ($decoded['project_id'] ?? '')),
            'client_email' => trim($decoded['client_email']),
            'private_key'  => $decoded['private_key'],
        ];
    }

    private function resolveSafePath(string $configuredPath): string
    {
        $isAbsolute = preg_match('/^(?:[A-Za-z]:[\\\\\/]|\/)/', $configuredPath) === 1;
        $fullPath   = $isAbsolute ? $configuredPath : (ROOTPATH . ltrim($configuredPath, '\\/'));

        $realPublic = realpath(FCPATH);
        $normalized = str_replace('\\', '/', $fullPath);
        if ($realPublic !== false) {
            $pubNorm = rtrim(str_replace('\\', '/', $realPublic), '/') . '/';
            $realTarget = realpath($fullPath);
            $checkNorm  = $realTarget !== false ? str_replace('\\', '/', $realTarget) : $normalized;
            if (str_starts_with(strtolower($checkNorm), strtolower($pubNorm))) {
                throw new FcmGatewayException('Berkas kredensial FCM dilarang berada di direktori public/.', 500, 'MISCONFIGURED');
            }
        }

        return $fullPath;
    }

    /**
     * @param array{project_id: string, client_email: string, private_key: string} $credentials
     */
    private function getAccessToken(array $credentials, bool $forceRefresh): string
    {
        $cacheKey = 'fcm_oauth_token_' . hash('sha256', $credentials['client_email']);
        if (! $forceRefresh) {
            try {
                $cached = $this->cache->get($cacheKey);
                if (is_string($cached) && trim($cached) !== '') {
                    return $cached;
                }
            } catch (Throwable $e) {
                log_message('warning', 'FCM OAuth cache read skipped: ' . $e->getMessage());
            }
        } else {
            try {
                $this->cache->delete($cacheKey);
            } catch (Throwable $e) {
                log_message('warning', 'FCM OAuth cache delete skipped: ' . $e->getMessage());
            }
        }

        $now    = time();
        $header = $this->base64UrlEncode((string) json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = $this->base64UrlEncode((string) json_encode([
            'iss'   => $credentials['client_email'],
            'scope' => self::FCM_SCOPE,
            'aud'   => self::GOOGLE_OAUTH_TOKEN_URL,
            'iat'   => $now,
            'exp'   => $now + 3600,
        ]));
        $signingInput = $header . '.' . $claims;

        $signature = '';
        $signed    = @openssl_sign($signingInput, $signature, $credentials['private_key'], OPENSSL_ALGO_SHA256);
        if (! $signed) {
            throw new FcmGatewayException('Gagal menandatangani JWT OAuth2 Firebase service account.', 500, 'OAUTH_SIGN_FAILED');
        }

        $assertion = $signingInput . '.' . $this->base64UrlEncode($signature);
        $client    = $this->resolveClient();

        try {
            $response = $client->post(self::GOOGLE_OAUTH_TOKEN_URL, [
                'connect_timeout' => 2.0,
                'timeout'         => 4.0,
                'headers'         => ['Accept' => 'application/json'],
                'form_params'     => [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion'  => $assertion,
                ],
            ]);
        } catch (Throwable $e) {
            throw new FcmGatewayException('Gagal menghubungi Google OAuth2 untuk token FCM.', 503, 'OAUTH_NETWORK_ERROR', $e);
        }

        $status  = $response->getStatusCode();
        $decoded = json_decode((string) $response->getBody(), true);
        if (
            $status < 200
            || $status >= 300
            || ! is_array($decoded)
            || ! is_string($decoded['access_token'] ?? null)
            || trim($decoded['access_token']) === ''
        ) {
            throw new FcmGatewayException("Gagal memperoleh access token OAuth2 FCM (HTTP {$status}).", 503, 'OAUTH_FAILED');
        }

        $token = trim($decoded['access_token']);
        try {
            $this->cache->save($cacheKey, $token, self::CACHE_TTL_SECONDS);
        } catch (Throwable $e) {
            log_message('warning', 'FCM OAuth cache save skipped: ' . $e->getMessage());
        }

        return $token;
    }

    /**
     * @param array<string, mixed> $payload
     *
     * @return array{status: int, decoded: array<string, mixed>|null}
     */
    private function postFcmMessage(string $url, string $accessToken, array $payload): array
    {
        $client = $this->resolveClient();

        try {
            $response = $client->post($url, [
                'connect_timeout' => 2.0,
                'timeout'         => 4.0,
                'headers'         => [
                    'Authorization' => 'Bearer ' . $accessToken,
                    'Accept'        => 'application/json',
                    'Content-Type'  => 'application/json',
                ],
                'json' => $payload,
            ]);
        } catch (Throwable $e) {
            throw new FcmGatewayException('Gagal mengirim payload push notification ke FCM.', 503, 'FCM_NETWORK_ERROR', $e);
        }

        $decoded = json_decode((string) $response->getBody(), true);

        return [
            'status'  => $response->getStatusCode(),
            'decoded' => is_array($decoded) ? $decoded : null,
        ];
    }

    /**
     * @param array<string, mixed>|null $decoded
     */
    private function extractFcmErrorCode(?array $decoded): string
    {
        if ($decoded === null || ! is_array($decoded['error'] ?? null)) {
            return 'UNKNOWN';
        }

        $error   = $decoded['error'];
        $details = $error['details'] ?? null;
        if (is_array($details)) {
            foreach ($details as $detail) {
                if (is_array($detail) && is_string($detail['errorCode'] ?? null) && $detail['errorCode'] !== '') {
                    return strtoupper(trim($detail['errorCode']));
                }
            }
        }

        if (is_string($error['status'] ?? null) && $error['status'] !== '') {
            return strtoupper(trim($error['status']));
        }

        return 'UNKNOWN';
    }

    private function resolveClient(): CURLRequest
    {
        if ($this->httpClient !== null) {
            return $this->httpClient;
        }

        return Services::curlrequest([
            'http_errors'     => false,
            'connect_timeout' => 2.0,
            'timeout'         => 4.0,
        ], null, null, false);
    }

    private function base64UrlEncode(string $input): string
    {
        return rtrim(strtr(base64_encode($input), '+/', '-_'), '=');
    }
}
