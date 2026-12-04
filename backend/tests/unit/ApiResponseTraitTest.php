<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\Test\CIUnitTestCase;
use Config\Services;

final class ApiResponseTraitTest extends CIUnitTestCase
{
    private function createHarness(): object
    {
        return new class () {
            use ApiResponseTrait;

            protected ResponseInterface $response;

            public function __construct()
            {
                $this->response = Services::response(null, false);
            }

            public function callSuccess(
                mixed $data,
                string $message = 'OK',
                int $statusCode = 200,
                array $links = [],
                ?array $meta = null,
            ): ResponseInterface {
                return $this->respondSuccess($data, $message, $statusCode, $links, $meta);
            }

            public function callError(
                string $code,
                string $message,
                int $statusCode = 400,
                ?array $errors = null,
            ): ResponseInterface {
                return $this->respondError($code, $message, $statusCode, $errors);
            }

            public function callPaginated(
                array $items,
                int $page,
                int $perPage,
                int $total,
                string $message = 'OK',
                array $links = [],
            ): ResponseInterface {
                return $this->respondPaginated($items, $page, $perPage, $total, $message, $links);
            }
        };
    }

    public function testRespondSuccessReturnsStandardOpenApiEnvelope(): void
    {
        $harness  = $this->createHarness();
        $response = $harness->callSuccess(
            ['service' => 'tunas-mekar-jaya-api'],
            'Tunas Mekar Jaya API is healthy',
            200,
            ['self' => '/api/v1/health'],
        );

        $this->assertSame(200, $response->getStatusCode());
        $payload = json_decode((string) $response->getBody(), true, 512, JSON_THROW_ON_ERROR);

        $this->assertSame('success', $payload['status']);
        $this->assertSame('Tunas Mekar Jaya API is healthy', $payload['message']);
        $this->assertSame(['service' => 'tunas-mekar-jaya-api'], $payload['data']);
        $this->assertSame(['self' => '/api/v1/health'], $payload['links']);
        $this->assertArrayNotHasKey('meta', $payload);
    }

    public function testRespondErrorReturnsStandardErrorResponseSchema(): void
    {
        $harness  = $this->createHarness();
        $response = $harness->callError(
            'VALIDATION_ERROR',
            'Permintaan tidak valid.',
            422,
            ['email' => 'Format email tidak valid.'],
        );

        $this->assertSame(422, $response->getStatusCode());
        $payload = json_decode((string) $response->getBody(), true, 512, JSON_THROW_ON_ERROR);

        $this->assertSame('error', $payload['status']);
        $this->assertSame('VALIDATION_ERROR', $payload['code']);
        $this->assertSame('Permintaan tidak valid.', $payload['message']);
        $this->assertSame(['email' => 'Format email tidak valid.'], $payload['errors']);
    }

    public function testRespondPaginatedBuildsPaginationMetaContract(): void
    {
        $harness  = $this->createHarness();
        $response = $harness->callPaginated([['id' => 1]], 1, 20, 45, 'Daftar produk', ['self' => '/api/v1/products']);

        $this->assertSame(200, $response->getStatusCode());
        $payload = json_decode((string) $response->getBody(), true, 512, JSON_THROW_ON_ERROR);

        $this->assertSame([
            'page'       => 1,
            'perPage'    => 20,
            'total'      => 45,
            'totalPages' => 3,
        ], $payload['meta']);

        $emptyResponse = $harness->callPaginated([], 1, 20, 0);
        $emptyBody     = (string) $emptyResponse->getBody();
        $emptyPayload  = json_decode($emptyBody, true, 512, JSON_THROW_ON_ERROR);
        $emptyObject   = json_decode($emptyBody, false, 512, JSON_THROW_ON_ERROR);
        $this->assertSame(0, $emptyPayload['meta']['totalPages']);
        $this->assertInstanceOf(\stdClass::class, $emptyObject->links);

        $emptyErrorsResponse = $harness->callError('BAD_REQUEST', 'Gagal.', 400, []);
        $emptyErrorsObject   = json_decode((string) $emptyErrorsResponse->getBody(), false, 512, JSON_THROW_ON_ERROR);
        $this->assertNull($emptyErrorsObject->errors);
    }
}
