<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Exceptions\ApiDomainException;
use App\Services\OrderPaymentService;
use App\Services\Payment\MidtransWebhookService;
use CodeIgniter\Test\CIUnitTestCase;

final class MidtransWebhookAndAutoCancelUnitTest extends CIUnitTestCase
{
    public function testFailsClosedWhenServerKeyMissingOrPlaceholder(): void
    {
        $service = new MidtransWebhookService('SB-Mid-server-REPLACE_ME', new OrderPaymentService());

        $this->expectException(ApiDomainException::class);
        $this->expectExceptionMessage('Webhook');

        $service->handleNotification([
            'order_id'           => 'TMJ-20261207-ABCD1234',
            'status_code'        => '200',
            'gross_amount'       => '150000.00',
            'signature_key'      => str_repeat('a', 128),
            'transaction_status' => 'settlement',
        ]);
    }

    public function testParseCentsAndValidateDecimalFormat(): void
    {
        $this->assertSame(17300000, MidtransWebhookService::parseGrossAmountCents('173000.00'));
        $this->assertSame(17300000, MidtransWebhookService::parseGrossAmountCents('173000'));
        $this->assertSame(17300050, MidtransWebhookService::parseGrossAmountCents('173000.5'));
        $this->assertNull(MidtransWebhookService::parseGrossAmountCents('1e5'));
        $this->assertNull(MidtransWebhookService::parseGrossAmountCents('-1000'));
        $this->assertNull(MidtransWebhookService::parseGrossAmountCents(' 1000 '));
        $this->assertNull(MidtransWebhookService::parseGrossAmountCents('999999999999999999.00'));
        $this->assertNull(MidtransWebhookService::parseGrossAmountCents('1234567890123456.00'));
    }

    public function testExtremeGrossAmountReturns422InsteadOf500TypeError(): void
    {
        $service = new MidtransWebhookService('SB-Mid-server-UNITTEST999', new OrderPaymentService());

        $this->expectException(ApiDomainException::class);
        $this->expectExceptionCode(422);

        $service->handleNotification([
            'order_id'           => 'TMJ-20261207-ABCD1234',
            'status_code'        => '200',
            'gross_amount'       => '999999999999999999.00',
            'signature_key'      => str_repeat('a', 128),
            'transaction_status' => 'settlement',
        ]);
    }

    public function testSignatureComputationUsesExactRawGrossAmountString(): void
    {
        $serverKey = 'SB-Mid-server-UNITTEST999';
        $sigWithDot = hash('sha512', 'TMJ-1' . '200' . '150000.00' . $serverKey);

        $this->assertTrue(
            MidtransWebhookService::verifySignature('TMJ-1', '200', '150000.00', $serverKey, $sigWithDot),
        );
        $this->assertFalse(
            MidtransWebhookService::verifySignature('TMJ-1', '200', '150000', $serverKey, $sigWithDot),
        );
        $this->assertFalse(
            MidtransWebhookService::verifySignature('TMJ-1', '200', '150000.00', $serverKey, 'wrong-sig'),
        );
    }
}
