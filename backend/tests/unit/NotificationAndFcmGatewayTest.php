<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Services\Notification\FcmGatewayException;
use App\Services\Notification\FirebaseFcmHttpV1Gateway;
use App\Services\Notification\NullFcmGateway;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\Response;
use CodeIgniter\Test\CIUnitTestCase;
use Config\Services;
use RuntimeException;

final class NotificationAndFcmGatewayTest extends CIUnitTestCase
{
    private ?string $tempCredPath = null;

    protected function tearDown(): void
    {
        if ($this->tempCredPath !== null && is_file($this->tempCredPath)) {
            @unlink($this->tempCredPath);
        }
        $this->tempCredPath = null;
        Services::resetSingle('fcmGateway');
        parent::tearDown();
    }

    public function testNullFcmGatewayFailsClosedInProduction(): void
    {
        $gateway = new NullFcmGateway('production');

        $this->expectException(RuntimeException::class);
        $gateway->sendToToken('token-abc-1234567890123456789012345678', 'Judul', 'Isi', ['order_id' => '1']);
    }

    public function testFirebaseGatewaySignsJwtPingsGoogleOAuthAndStringifiesPayload(): void
    {
        $credFile = $this->createTempServiceAccountJson();

        $mockClient = $this->createMock(CURLRequest::class);

        $oauthResp = $this->createMock(Response::class);
        $oauthResp->method('getStatusCode')->willReturn(200);
        $oauthResp->method('getBody')->willReturn(json_encode([
            'access_token' => 'ya29.test-oauth-access-token',
            'expires_in'   => 3600,
        ], JSON_THROW_ON_ERROR));

        $fcmResp = $this->createMock(Response::class);
        $fcmResp->method('getStatusCode')->willReturn(200);
        $fcmResp->method('getBody')->willReturn(json_encode([
            'name' => 'projects/tunas-mekar-jaya/messages/msg-001',
        ], JSON_THROW_ON_ERROR));

        $callUrls = [];
        $mockClient->expects($this->exactly(2))
            ->method('post')
            ->willReturnCallback(function (string $url, array $options) use (&$callUrls, $oauthResp, $fcmResp) {
                $callUrls[] = ['url' => $url, 'options' => $options];

                if (count($callUrls) === 1) {
                    return $oauthResp;
                }

                return $fcmResp;
            });

        $gateway = new FirebaseFcmHttpV1Gateway(
            'tunas-mekar-jaya',
            $credFile,
            $mockClient,
            cache(),
        );

        $gateway->sendToToken(
            'device-token-valid-012345678901234567890123456789',
            'Pembayaran Diterima',
            'Pesanan TMJ-001 sedang diproses.',
            [
                'order_id'   => 42,
                'order_code' => 'TMJ-001',
                'deep_link'  => '/orders/42',
            ],
        );

        $this->assertCount(2, $callUrls);
        $this->assertSame('https://oauth2.googleapis.com/token', $callUrls[0]['url']);
        $this->assertSame(2.0, $callUrls[0]['options']['connect_timeout'] ?? null);
        $this->assertSame(4.0, $callUrls[0]['options']['timeout'] ?? null);

        $fcmCall = $callUrls[1];
        $this->assertSame(
            'https://fcm.googleapis.com/v1/projects/tunas-mekar-jaya/messages:send',
            $fcmCall['url'],
        );
        $this->assertSame(
            'Bearer ya29.test-oauth-access-token',
            $fcmCall['options']['headers']['Authorization'] ?? null,
        );
        $this->assertSame('42', $fcmCall['options']['json']['message']['data']['order_id'] ?? null);
        $this->assertSame('/orders/42', $fcmCall['options']['json']['message']['data']['deep_link'] ?? null);
    }

    public function testFirebaseGatewayMapsUnregisteredErrorCodeAndSanitizesLog(): void
    {
        $credFile = $this->createTempServiceAccountJson();

        $mockClient = $this->createMock(CURLRequest::class);

        $oauthResp = $this->createMock(Response::class);
        $oauthResp->method('getStatusCode')->willReturn(200);
        $oauthResp->method('getBody')->willReturn(json_encode([
            'access_token' => 'ya29.test-oauth-access-token-2',
            'expires_in'   => 3600,
        ], JSON_THROW_ON_ERROR));

        $fcmErrResp = $this->createMock(Response::class);
        $fcmErrResp->method('getStatusCode')->willReturn(404);
        $fcmErrResp->method('getBody')->willReturn(json_encode([
            'error' => [
                'code'    => 404,
                'message' => 'Requested entity was not found.',
                'status'  => 'NOT_FOUND',
                'details' => [
                    [
                        '@type'     => 'type.googleapis.com/google.firebase.fcm.v1.FcmError',
                        'errorCode' => 'UNREGISTERED',
                    ],
                ],
            ],
        ], JSON_THROW_ON_ERROR));

        $mockClient->method('post')->willReturnOnConsecutiveCalls($oauthResp, $fcmErrResp);

        $gateway = new FirebaseFcmHttpV1Gateway(
            'tunas-mekar-jaya',
            $credFile,
            $mockClient,
            cache(),
        );

        try {
            $gateway->sendToToken(
                'secret-device-token-should-not-leak-0123456789012345',
                'Judul',
                'Pesan',
                ['order_id' => '9'],
            );
            $this->fail('Seharusnya melempar FcmGatewayException.');
        } catch (FcmGatewayException $e) {
            $this->assertSame(404, $e->getStatusCode());
            $this->assertSame('UNREGISTERED', $e->getFcmErrorCode());
            $this->assertTrue($e->isPermanentTokenError());
            $this->assertStringNotContainsString('secret-device-token-should-not-leak', $e->getMessage());
            $this->assertStringNotContainsString('ya29.test-oauth-access-token-2', $e->getMessage());
        }
    }

    public function testFirebaseGatewayRejectsCredentialPathInsidePublicDirectory(): void
    {
        $publicUnsafePath = FCPATH . 'unsafe-firebase-sa.json';
        $gateway          = new FirebaseFcmHttpV1Gateway('tunas-mekar-jaya', $publicUnsafePath);

        $this->expectException(FcmGatewayException::class);
        $gateway->sendToToken('device-token-valid-012345678901234567890123456789', 'Judul', 'Isi');
    }

    public function testFirebaseGatewayReusesCachedOAuthTokenAndRetriesOnceOn401AndOmitsEmptyData(): void
    {
        $credFile = $this->createTempServiceAccountJson();
        cache()->clean();

        $mockClient = $this->createMock(CURLRequest::class);

        $oauth1 = $this->createMock(Response::class);
        $oauth1->method('getStatusCode')->willReturn(200);
        $oauth1->method('getBody')->willReturn(json_encode([
            'access_token' => 'ya29.token-1',
            'expires_in'   => 3600,
        ], JSON_THROW_ON_ERROR));

        $fcmOk1 = $this->createMock(Response::class);
        $fcmOk1->method('getStatusCode')->willReturn(200);
        $fcmOk1->method('getBody')->willReturn('{"name":"projects/p/messages/1"}');

        $fcm401 = $this->createMock(Response::class);
        $fcm401->method('getStatusCode')->willReturn(401);
        $fcm401->method('getBody')->willReturn('{"error":{"code":401,"status":"UNAUTHENTICATED"}}');

        $oauth2 = $this->createMock(Response::class);
        $oauth2->method('getStatusCode')->willReturn(200);
        $oauth2->method('getBody')->willReturn(json_encode([
            'access_token' => 'ya29.token-2',
            'expires_in'   => 3600,
        ], JSON_THROW_ON_ERROR));

        $fcmOk2 = $this->createMock(Response::class);
        $fcmOk2->method('getStatusCode')->willReturn(200);
        $fcmOk2->method('getBody')->willReturn('{"name":"projects/p/messages/2"}');

        $calls = [];
        $mockClient->expects($this->exactly(5))
            ->method('post')
            ->willReturnCallback(function (string $url, array $options) use (&$calls, $oauth1, $fcmOk1, $fcm401, $oauth2, $fcmOk2) {
                $calls[] = ['url' => $url, 'options' => $options];

                return match (count($calls)) {
                    1       => $oauth1,
                    2       => $fcmOk1,
                    3       => $fcm401,
                    4       => $oauth2,
                    default => $fcmOk2,
                };
            });

        $gateway = new FirebaseFcmHttpV1Gateway('tunas-mekar-jaya', $credFile, $mockClient, cache());
        $tok     = 'device-token-valid-012345678901234567890123456789';

        // Call 1 & Call 2 (with empty data -> key `data` tidak boleh ada): call 2 hit OAuth cache lalu 401 -> refresh -> ok!
        $gateway->sendToToken($tok, 'Judul 1', 'Body 1', ['nullable' => null]);
        $gateway->sendToToken($tok, 'Judul 2', 'Body 2');

        $this->assertArrayNotHasKey('data', $calls[1]['options']['json']['message']);
        $this->assertSame('Bearer ya29.token-1', $calls[2]['options']['headers']['Authorization']);
        $this->assertSame('Bearer ya29.token-2', $calls[4]['options']['headers']['Authorization']);
    }

    private function createTempServiceAccountJson(): string
    {
        $cnfPath = WRITEPATH . 'cache/test-openssl-' . uniqid('', true) . '.cnf';
        file_put_contents($cnfPath, "[req]\ndistinguished_name = req_distinguished_name\n[req_distinguished_name]\n");

        try {
            $res = openssl_pkey_new([
                'config'           => $cnfPath,
                'private_key_bits' => 2048,
                'private_key_type' => OPENSSL_KEYTYPE_RSA,
            ]);
            if ($res === false) {
                $this->fail('Gagal membuat RSA key sementara untuk unit test: ' . (openssl_error_string() ?: 'unknown'));
            }

            $privateKeyPem = '';
            openssl_pkey_export($res, $privateKeyPem, null, ['config' => $cnfPath]);
        } finally {
            @unlink($cnfPath);
        }

        $payload = [
            'type'         => 'service_account',
            'project_id'   => 'tunas-mekar-jaya',
            'client_email' => 'firebase-adminsdk-test@tunas-mekar-jaya.iam.gserviceaccount.com',
            'private_key'  => $privateKeyPem,
            'token_uri'    => 'https://oauth2.googleapis.com/token',
        ];

        $path = WRITEPATH . 'cache/test-sa-' . uniqid('', true) . '.json';
        file_put_contents($path, json_encode($payload, JSON_THROW_ON_ERROR));
        $this->tempCredPath = $path;

        return $path;
    }
}
