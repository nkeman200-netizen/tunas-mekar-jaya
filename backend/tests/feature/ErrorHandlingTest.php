<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Exceptions\ApiDomainException;
use App\Exceptions\ApiExceptionHandler;
use App\Exceptions\DatabaseHealthException;
use CodeIgniter\Exceptions\PageNotFoundException;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\SiteURI;
use CodeIgniter\HTTP\UserAgent;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\FeatureTestTrait;
use CodeIgniter\Validation\Exceptions\ValidationException;
use Config\App;
use Config\Services;
use RuntimeException;

final class ErrorHandlingTest extends CIUnitTestCase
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

    public function testUnknownApiRouteReturnsStandardJson404WithRateLimitAndCorsHeaders(): void
    {
        putenv('CORS_ALLOWED_ORIGINS=http://localhost:3000');
        $_ENV['CORS_ALLOWED_ORIGINS']    = 'http://localhost:3000';
        $_SERVER['CORS_ALLOWED_ORIGINS'] = 'http://localhost:3000';

        $result = $this->withHeaders([
            'Accept' => 'application/json',
            'Origin' => 'http://localhost:3000',
        ])->get('/api/v1/tidak-ada-sama-sekali');

        $result->assertStatus(404);
        $result->assertHeader('Content-Type', 'application/json; charset=UTF-8');
        $result->assertHeader('X-RateLimit-Limit', '60');
        $result->assertHeader('X-RateLimit-Remaining', '59');
        $result->assertHeader('Access-Control-Allow-Origin', 'http://localhost:3000');

        $body = (string) $result->response()->getBody();
        $this->assertStringNotContainsString('<!DOCTYPE html>', $body);
        $this->assertStringNotContainsString('"trace"', $body);

        $json = json_decode($body, true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $json['status']);
        $this->assertSame('NOT_FOUND', $json['code']);
        $this->assertIsString($json['message']);
        $this->assertArrayHasKey('errors', $json);
        $this->assertNull($json['errors']);
    }

    public function testWrongHttpMethodOnApiRouteReturnsJsonErrorWithoutHtml(): void
    {
        $result = $this->withHeaders(['Accept' => 'application/json'])
            ->post('/api/v1/health');

        $status = $result->response()->getStatusCode();
        $this->assertContains($status, [404, 405]);

        $body = (string) $result->response()->getBody();
        $this->assertStringNotContainsString('<!DOCTYPE html>', $body);

        $json = json_decode($body, true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $json['status']);
        $this->assertNotEmpty($json['code']);
        $this->assertArrayHasKey('errors', $json);
    }

    public function testApiResponsesNeverExposeDebugToolbarHeaders(): void
    {
        $result = $this->get('/api/v1/health');

        $this->assertNull($result->response()->getHeader('Debugbar-Time'));
        $this->assertNull($result->response()->getHeader('Debugbar-Link'));
    }

    public function testApiExceptionHandlerMasksSqlAndStackTraceOn500EvenWhenCiDebugEnabled(): void
    {
        $handler  = new ApiExceptionHandler();
        $app      = new App();
        $request  = new IncomingRequest($app, new SiteURI($app, 'api/v1/health'), null, new UserAgent());
        $response = Services::response(null, false);

        $handler->handle(
            new RuntimeException('SQLSTATE[28000]: Access denied for user root@127.0.0.1 in /var/www/secret.php'),
            $request,
            $response,
            500,
            1,
        );

        $this->assertSame(500, $response->getStatusCode());
        $body = (string) $response->getBody();
        $this->assertStringNotContainsString('<!DOCTYPE html>', $body);
        $this->assertStringNotContainsString('SQLSTATE', $body);
        $this->assertStringNotContainsString('root@127.0.0.1', $body);
        $this->assertStringNotContainsString('secret.php', $body);

        $json = json_decode($body, true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $json['status']);
        $this->assertSame('INTERNAL_SERVER_ERROR', $json['code']);
        $this->assertNull($json['errors']);
    }

    public function testApiExceptionHandlerMaps503422405And404Safely(): void
    {
        $handler = new ApiExceptionHandler();
        $app     = new App();
        $request = new IncomingRequest($app, new SiteURI($app, 'api/v1/health'), null, new UserAgent());

        $cases = [
            [new DatabaseHealthException('raw db host 127.0.0.1 leaked'), 503, 503, 'SERVICE_UNAVAILABLE'],
            [new ValidationException('Invalid payload'), 422, 422, 'VALIDATION_ERROR'],
            [new HTTPException('Method Not Allowed', 405), 405, 405, 'METHOD_NOT_ALLOWED'],
            [PageNotFoundException::forPageNotFound('missing'), 404, 404, 'NOT_FOUND'],
        ];

        foreach ($cases as [$exception, $inputStatus, $expectedStatus, $expectedCode]) {
            $response = Services::response(null, false);
            $handler->handle($exception, $request, $response, $inputStatus, 1);

            $this->assertSame($expectedStatus, $response->getStatusCode());
            $body = (string) $response->getBody();
            $this->assertStringNotContainsString('127.0.0.1', $body);

            $json = json_decode($body, true, 512, JSON_THROW_ON_ERROR);
            $this->assertSame('error', $json['status']);
            $this->assertSame($expectedCode, $json['code']);
            $this->assertNull($json['errors']);
        }
    }

    public function testApiDomainExceptionRendersNonSharedResponseAndMapsInApiExceptionHandler(): void
    {
        $exception = new ApiDomainException(
            'RATE_LIMIT_EXCEEDED',
            'Terlalu banyak percobaan login.',
            429,
            ['email' => 'Akun sementara dikunci.'],
            ['Retry-After' => '120'],
        );

        // 1. Jalur ResponsableInterface memakai non-shared response (tidak mencemari Services::response())
        $directResponse = $exception->getResponse();
        $this->assertSame(429, $directResponse->getStatusCode());
        $this->assertSame('120', $directResponse->getHeaderLine('Retry-After'));
        $this->assertSame('', Services::response()->getHeaderLine('Retry-After'));

        $directJson = json_decode((string) $directResponse->getBody(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $directJson['status']);
        $this->assertSame('RATE_LIMIT_EXCEEDED', $directJson['code']);
        $this->assertSame(['email' => 'Akun sementara dikunci.'], $directJson['errors']);

        // 2. Jalur lapis kedua ApiExceptionHandler::handle() meneruskan status, errors, & headers
        $handler  = new ApiExceptionHandler();
        $app      = new App();
        $request  = new IncomingRequest($app, new SiteURI($app, 'api/v1/auth/login'), null, new UserAgent());
        $response = Services::response(null, false);

        $handler->handle($exception, $request, $response, 500, 1);

        $this->assertSame(429, $response->getStatusCode());
        $this->assertSame('120', $response->getHeaderLine('Retry-After'));

        $handlerJson = json_decode((string) $response->getBody(), true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('error', $handlerJson['status']);
        $this->assertSame('RATE_LIMIT_EXCEEDED', $handlerJson['code']);
        $this->assertSame(['email' => 'Akun sementara dikunci.'], $handlerJson['errors']);
    }
}
