<?php

declare(strict_types=1);

namespace Tests\Support;

use App\Services\Notification\FcmGatewayException;
use App\Services\Notification\FcmGatewayInterface;

final class FakeFcmGateway implements FcmGatewayInterface
{
    /** @var list<array{token: string, title: string, body: string, data: array<string, string>}> */
    public array $sentMessages = [];

    /** @var array<string, array{code: string, http_status: int, message: string}> */
    public array $failuresByToken = [];

    public ?string $globalFailureMessage = null;

    public int $globalFailureStatus = 503;

    public string $globalFailureCode = 'UNAVAILABLE';

    public function sendToToken(string $token, string $title, string $body, array $data = []): void
    {
        $stringData = [];
        foreach ($data as $key => $value) {
            $stringData[(string) $key] = (string) $value;
        }

        $this->sentMessages[] = [
            'token' => $token,
            'title' => $title,
            'body'  => $body,
            'data'  => $stringData,
        ];

        if ($this->globalFailureMessage !== null) {
            throw new FcmGatewayException(
                $this->globalFailureMessage,
                $this->globalFailureStatus,
                $this->globalFailureCode,
            );
        }

        if (isset($this->failuresByToken[$token])) {
            $cfg = $this->failuresByToken[$token];

            throw new FcmGatewayException(
                $cfg['message'],
                $cfg['http_status'],
                $cfg['code'],
            );
        }
    }
}
