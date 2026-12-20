<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Services\Payment\MidtransGatewayException;
use App\Services\Payment\MidtransHttpGateway;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\Response;
use CodeIgniter\Test\CIUnitTestCase;

final class MidtransHttpGatewayTest extends CIUnitTestCase
{
    public function testFailsClosedWhenServerKeyMissingOrPlaceholder(): void
    {
        $gateway = new MidtransHttpGateway('SB-Mid-server-REPLACE_ME', false);

        $this->expectException(MidtransGatewayException::class);
        $gateway->createSnapTransaction([
            'transaction_details' => [
                'order_id'     => 'TMJ-TEST-001',
                'gross_amount' => 50000,
            ],
        ]);
    }

    public function testCreateSnapTransactionUsesBasicAuthAndSandboxEndpoint(): void
    {
        $mockClient = $this->createMock(CURLRequest::class);
        $mockResp   = $this->createMock(Response::class);
        $mockResp->method('getStatusCode')->willReturn(201);
        $mockResp->method('getBody')->willReturn(json_encode([
            'token'        => 'snap-sandbox-abc123',
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-sandbox-abc123',
        ], JSON_THROW_ON_ERROR));

        $expectedAuth = 'Basic ' . base64_encode('SB-Mid-server-REALTEST123:');

        $mockClient->expects($this->once())
            ->method('post')
            ->with(
                'https://app.sandbox.midtrans.com/snap/v1/transactions',
                $this->callback(static function (array $options) use ($expectedAuth): bool {
                    return ($options['headers']['Authorization'] ?? '') === $expectedAuth
                        && ($options['headers']['Accept'] ?? '') === 'application/json'
                        && ($options['json']['transaction_details']['order_id'] ?? '') === 'TMJ-2026-0001'
                        && ($options['json']['transaction_details']['gross_amount'] ?? 0) === 125000;
                }),
            )
            ->willReturn($mockResp);

        $gateway = new MidtransHttpGateway(
            'SB-Mid-server-REALTEST123',
            false,
            null,
            null,
            $mockClient,
        );

        $result = $gateway->createSnapTransaction([
            'transaction_details' => [
                'order_id'     => 'TMJ-2026-0001',
                'gross_amount' => 125000,
            ],
        ]);

        $this->assertSame('snap-sandbox-abc123', $result['token']);
        $this->assertSame('https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-sandbox-abc123', $result['redirect_url']);
    }

    public function testGetTransactionStatusParsesResponseAndPropagates404(): void
    {
        $mockClient = $this->createMock(CURLRequest::class);
        $okResp     = $this->createMock(Response::class);
        $okResp->method('getStatusCode')->willReturn(200);
        $okResp->method('getBody')->willReturn(json_encode([
            'status_code'        => '200',
            'order_id'           => 'TMJ-2026-0002',
            'transaction_id'     => 'tx-999',
            'transaction_status' => 'settlement',
            'payment_type'       => 'qris',
            'fraud_status'       => 'accept',
        ], JSON_THROW_ON_ERROR));

        $notFoundResp = $this->createMock(Response::class);
        $notFoundResp->method('getStatusCode')->willReturn(404);
        $notFoundResp->method('getBody')->willReturn(json_encode([
            'status_code'    => '404',
            'status_message' => "Transaction doesn't exist.",
        ], JSON_THROW_ON_ERROR));

        $mockClient->expects($this->exactly(2))
            ->method('get')
            ->willReturnOnConsecutiveCalls($okResp, $notFoundResp);

        $gateway = new MidtransHttpGateway(
            'SB-Mid-server-REALTEST123',
            false,
            null,
            null,
            $mockClient,
        );

        $status = $gateway->getTransactionStatus('TMJ-2026-0002');
        $this->assertSame('settlement', $status['transaction_status']);
        $this->assertSame('qris', $status['payment_type']);

        try {
            $gateway->getTransactionStatus('TMJ-2026-MISSING');
            $this->fail('Expected MidtransGatewayException on 404');
        } catch (MidtransGatewayException $e) {
            $this->assertSame(404, $e->getStatusCode());
        }
    }

    public function testDefaultCurlClientInstantiatesWithoutTypeError(): void
    {
        $gateway = new MidtransHttpGateway('SB-Mid-server-REALTEST123', false, 'http://127.0.0.1:1');

        $this->expectException(MidtransGatewayException::class);
        $gateway->createSnapTransaction([
            'transaction_details' => [
                'order_id'     => 'TMJ-LOCAL-TEST',
                'gross_amount' => 10000,
            ],
        ]);
    }
}
