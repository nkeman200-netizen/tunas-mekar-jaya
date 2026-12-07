<?php

declare(strict_types=1);

namespace App\Services\Notification;

use RuntimeException;
use Throwable;

final class FcmGatewayException extends RuntimeException
{
    public function __construct(
        string $message,
        private readonly int $statusCode = 500,
        private readonly string $fcmErrorCode = '',
        ?Throwable $previous = null,
    ) {
        parent::__construct($message, $statusCode, $previous);
    }

    public function getStatusCode(): int
    {
        return $this->statusCode;
    }

    public function getFcmErrorCode(): string
    {
        return $this->fcmErrorCode;
    }

    public function isPermanentTokenError(): bool
    {
        return in_array($this->fcmErrorCode, ['UNREGISTERED', 'INVALID_ARGUMENT'], true)
            || $this->statusCode === 404;
    }
}
