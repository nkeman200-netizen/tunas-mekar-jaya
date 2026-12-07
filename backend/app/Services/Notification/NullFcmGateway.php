<?php

declare(strict_types=1);

namespace App\Services\Notification;

use RuntimeException;

final class NullFcmGateway implements FcmGatewayInterface
{
    public function __construct(
        private readonly string $environment = ENVIRONMENT,
    ) {
    }

    public function sendToToken(string $token, string $title, string $body, array $data = []): void
    {
        if ($this->environment === 'production') {
            throw new RuntimeException(
                'FCM_DRIVER=null dilarang keras pada environment production (fail-closed).'
            );
        }
        // No-op terisolasi khusus environment testing / non-production tanpa push keluar.
    }
}
