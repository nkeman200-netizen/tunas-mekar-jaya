<?php

declare(strict_types=1);

namespace App\Services\Payment;

use RuntimeException;
use Throwable;

final class MidtransGatewayException extends RuntimeException
{
    private int $statusCode;

    public function __construct(string $message, int $statusCode = 502, ?Throwable $previous = null)
    {
        parent::__construct($message, $statusCode, $previous);
        $this->statusCode = $statusCode;
    }

    public function getStatusCode(): int
    {
        return $this->statusCode;
    }
}
