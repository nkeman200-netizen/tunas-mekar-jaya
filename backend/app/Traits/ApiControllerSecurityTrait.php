<?php

declare(strict_types=1);

namespace App\Traits;

use App\DTO\AuthenticatedUser;
use App\Exceptions\ApiDomainException;
use App\Services\Support\HttpRequestSupport;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

trait ApiControllerSecurityTrait
{
    protected function requireAuthenticatedUser(): AuthenticatedUser
    {
        $user = Services::authContext()->user($this->request);
        if ($user === null) {
            throw new ApiDomainException('UNAUTHORIZED', 'Token autentikasi wajib disertakan.', 401);
        }

        return $user;
    }

    protected function applyNoStoreHeaders(ResponseInterface $response): ResponseInterface
    {
        return $response
            ->removeHeader('Cache-Control')
            ->setHeader('Cache-Control', 'no-store')
            ->setHeader('Pragma', 'no-cache');
    }

    protected function parsePositiveId(string|int $rawId, string $resourceLabel = 'Sumber daya'): int
    {
        return HttpRequestSupport::parsePositiveId($rawId, $resourceLabel);
    }

    /**
     * @return array<string, mixed>
     */
    protected function parseRequiredJsonObjectBody(): array
    {
        /** @var IncomingRequest $request */
        $request = $this->request;

        return HttpRequestSupport::decodeJsonObjectBody((string) $request->getBody(), false);
    }

    /**
     * @return array<string, mixed>
     */
    protected function parseOptionalJsonObjectBody(): array
    {
        /** @var IncomingRequest $request */
        $request = $this->request;

        return HttpRequestSupport::decodeJsonObjectBody((string) $request->getBody(), true);
    }
}
