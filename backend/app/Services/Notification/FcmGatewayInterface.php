<?php

declare(strict_types=1);

namespace App\Services\Notification;

interface FcmGatewayInterface
{
    /**
     * Mengirim Push Notification ke 1 device token via FCM HTTP v1 API.
     *
     * @param array<string, string|int|float|bool|null> $data
     *
     * @throws FcmGatewayException
     */
    public function sendToToken(string $token, string $title, string $body, array $data = []): void;
}
