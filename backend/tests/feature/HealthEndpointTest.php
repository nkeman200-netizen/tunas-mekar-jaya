<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Filters\RateLimitFilter;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\SiteURI;
use CodeIgniter\HTTP\UserAgent;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\FeatureTestTrait;
use Config\App;
use Config\Services;

final class HealthEndpointTest extends CIUnitTestCase
{
    use FeatureTestTrait;

    private ?string $previousCorsOrigins = null;

    protected function setUp(): void
    {
        parent::setUp();
        Services::resetSingle('response');
        Services::resetSingle('cors');
        Services::cache()->clean();
        $_SERVER['REMOTE_ADDR'] = '127.0.0.1';

        $existing                  = getenv('CORS_ALLOWED_ORIGINS');
        $this->previousCorsOrigins = $existing === false ? null : $existing;
    }

    protected function tearDown(): void
    {
        if ($this->previousCorsOrigins === null) {
            putenv('CORS_ALLOWED_ORIGINS');
            unset($_ENV['CORS_ALLOWED_ORIGINS'], $_SERVER['CORS_ALLOWED_ORIGINS']);
        } else {
            putenv('CORS_ALLOWED_ORIGINS=' . $this->previousCorsOrigins);
            $_ENV['CORS_ALLOWED_ORIGINS']    = $this->previousCorsOrigins;
            $_SERVER['CORS_ALLOWED_ORIGINS'] = $this->previousCorsOrigins;
        }

        parent::tearDown();
    }

    private function setCorsOrigins(string $value): void
    {
        putenv('CORS_ALLOWED_ORIGINS=' . $value);
        $_ENV['CORS_ALLOWED_ORIGINS']    = $value;
        $_SERVER['CORS_ALLOWED_ORIGINS'] = $value;
        Services::resetSingle('cors');
    }

    public function testGetHealthMatchesOpenApiContractAndDecrementsRateLimitHeader(): void
    {
        $first = $this->get('/api/v1/health');

        $first->assertStatus(200);
        $first->assertHeader('Cache-Control', 'no-store');
        $first->assertHeader('ETag', 'W/"health-v1-1.0.0"');
        $first->assertHeader('X-RateLimit-Limit', '60');
        $first->assertHeader('X-RateLimit-Remaining', '59');

        $json = json_decode((string) $first->response()->getBody(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('success', $json['status']);
        $this->assertSame('Tunas Mekar Jaya API is healthy', $json['message']);
        $this->assertSame('tunas-mekar-jaya-api', $json['data']['service']);
        $this->assertSame('1.0.0', $json['data']['version']);
        $this->assertNotEmpty($json['data']['timestamp']);
        $this->assertSame('/api/v1/health', $json['links']['self']);

        $second = $this->get('/api/v1/health');
        $second->assertStatus(200);
        $second->assertHeader('X-RateLimit-Remaining', '58');
    }

    public function testRateLimitHandlesIpv6LoopbackSafelyWithoutFileCacheCrash(): void
    {
        $_SERVER['REMOTE_ADDR'] = '::1';

        $result = $this->get('/api/v1/health');
        $result->assertStatus(200);
        $result->assertHeader('X-RateLimit-Limit', '60');
    }

    public function testRateLimitFilterReturns429WithRetryAfterWhenQuotaExceeded(): void
    {
        $filter  = new RateLimitFilter();
        $app     = new App();
        $uri     = new SiteURI($app, 'api/v1/health');
        $request = new IncomingRequest($app, $uri, null, new UserAgent());

        $args = ['2', '60', 'health_test_scope'];

        $this->assertNull($filter->before($request, $args));
        $this->assertNull($filter->before($request, $args));

        $blockedResponse = $filter->before($request, $args);
        $this->assertNotNull($blockedResponse);
        $this->assertSame(429, $blockedResponse->getStatusCode());
        $this->assertSame('0', $blockedResponse->getHeaderLine('X-RateLimit-Remaining'));
        $this->assertGreaterThanOrEqual(1, (int) $blockedResponse->getHeaderLine('Retry-After'));

        $payload = json_decode((string) $blockedResponse->getBody(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $payload['status']);
        $this->assertSame('RATE_LIMIT_EXCEEDED', $payload['code']);
        $this->assertNull($payload['errors']);
    }

    public function testCorsPreflightAllowsConfiguredOrigin(): void
    {
        $this->setCorsOrigins('http://localhost:3000,http://localhost:8080');

        $allowed = $this->withHeaders([
            'Origin'                        => 'http://localhost:3000',
            'Access-Control-Request-Method' => 'GET',
        ])->call('OPTIONS', '/api/v1/health');

        $this->assertSame('http://localhost:3000', $allowed->response()->getHeaderLine('Access-Control-Allow-Origin'));
        $this->assertNotSame('true', strtolower($allowed->response()->getHeaderLine('Access-Control-Allow-Credentials')));
    }

    public function testCorsPreflightFailsClosedForUnknownOrigin(): void
    {
        $this->setCorsOrigins('http://localhost:3000,http://localhost:8080');

        $blocked = $this->withHeaders([
            'Origin'                        => 'https://evil.example.com',
            'Access-Control-Request-Method' => 'GET',
        ])->call('OPTIONS', '/api/v1/health');

        $this->assertSame('', $blocked->response()->getHeaderLine('Access-Control-Allow-Origin'));
    }

    public function testCorsPreflightFailsClosedWhenEnvEmptyOrWildcard(): void
    {
        foreach (['', '*'] as $unsafeValue) {
            Services::resetSingle('response');
            $this->setCorsOrigins($unsafeValue);

            $response = $this->withHeaders([
                'Origin'                        => 'http://localhost:3000',
                'Access-Control-Request-Method' => 'GET',
            ])->call('OPTIONS', '/api/v1/health');

            $this->assertSame('', $response->response()->getHeaderLine('Access-Control-Allow-Origin'));
        }
    }

    public function testAuthRoute429PreservesTighterRateLimitHeadersEndToEnd(): void
    {
        // Rute POST /api/v1/auth/login memiliki bucket 15/60 detik (auth_login) yang lebih ketat dari 60/60 global.
        // Payload tidak valid (422) tetap menghitung kuota IP dan tidak menyentuh DB.
        for ($i = 1; $i <= 15; $i++) {
            $res = $this->withHeaders([
                'Accept'       => 'application/json',
                'Content-Type' => 'application/json',
            ])->withBody('{}')->call('POST', '/api/v1/auth/login');

            $res->assertStatus(422);
            $res->assertHeader('X-RateLimit-Limit', '15');
            $res->assertHeader('X-RateLimit-Remaining', (string) (15 - $i));
        }

        $blocked = $this->withHeaders([
            'Accept'       => 'application/json',
            'Content-Type' => 'application/json',
        ])->withBody('{}')->call('POST', '/api/v1/auth/login');

        $blocked->assertStatus(429);
        $blocked->assertHeader('X-RateLimit-Limit', '15');
        $blocked->assertHeader('X-RateLimit-Remaining', '0');
        $this->assertGreaterThanOrEqual(1, (int) $blocked->response()->getHeaderLine('Retry-After'));

        $payload = json_decode((string) $blocked->response()->getBody(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $payload['status']);
        $this->assertSame('RATE_LIMIT_EXCEEDED', $payload['code']);
    }
}
