<?php

declare(strict_types=1);

namespace App\Exceptions;

use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\HTTP\ResponsableInterface;
use Config\Services;
use RuntimeException;

final class ApiDomainException extends RuntimeException implements ResponsableInterface
{
    /**
     * @param array<string, string>|null $errors
     * @param array<string, string>      $headers
     */
    public function __construct(
        private readonly string $errorCode,
        string $message,
        private readonly int $statusCode = 400,
        private readonly ?array $errors = null,
        private readonly array $headers = [],
    ) {
        parent::__construct($message, $statusCode);
    }

    public function getErrorCode(): string
    {
        return $this->errorCode;
    }

    public function getStatusCode(): int
    {
        return $this->statusCode;
    }

    /**
     * @return array<string, string>|null
     */
    public function getErrors(): ?array
    {
        return ($this->errors === null || $this->errors === []) ? null : $this->errors;
    }

    /**
     * @return array<string, string>
     */
    public function getHeaders(): array
    {
        return $this->headers;
    }

    public function getResponse(): ResponseInterface
    {
        // Wajib non-shared response instance agar header seperti Retry-After tidak bocor antar request di FeatureTestTrait
        $response = Services::response(null, false)
            ->setStatusCode($this->statusCode);

        foreach ($this->headers as $name => $value) {
            $response->setHeader($name, $value);
        }

        return $response->setJSON([
            'status'  => 'error',
            'code'    => $this->errorCode,
            'message' => $this->getMessage(),
            'errors'  => $this->getErrors(),
        ]);
    }
}
