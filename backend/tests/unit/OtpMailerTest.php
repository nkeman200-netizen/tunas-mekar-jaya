<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Services\Mail\LogOtpMailer;
use App\Services\Mail\SmtpOtpMailer;
use CodeIgniter\Test\CIUnitTestCase;
use Config\Services;
use RuntimeException;
use Tests\Support\AuthTestFixtureTrait;

final class OtpMailerTest extends CIUnitTestCase
{
    use AuthTestFixtureTrait;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();
    }

    protected function tearDown(): void
    {
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testLogOtpMailerSucceedsInTestingAndDevelopmentEnvironments(): void
    {
        $testingMailer = new LogOtpMailer('testing');
        $testingMailer->sendOtp('pembeli@example.com', 'Pembeli Uji', '123456', 10);

        $devMailer = new LogOtpMailer('development');
        $devMailer->sendOtp('pembeli@example.com', 'Pembeli Uji', '654321', 10);

        $this->addToAssertionCount(2);
    }

    public function testLogOtpMailerFailsClosedInProductionEnvironment(): void
    {
        $prodMailer = new LogOtpMailer('production');

        $this->expectException(RuntimeException::class);
        $prodMailer->sendOtp('pembeli@example.com', 'Pembeli Uji', '123456', 10);
    }

    public function testServicesOtpMailerResolvesLogOrSmtpDriverFromEnvironment(): void
    {
        $this->setTestEnv('MAIL_DRIVER', 'log');
        $this->assertInstanceOf(LogOtpMailer::class, Services::otpMailer(false));

        $this->setTestEnv('MAIL_DRIVER', 'smtp');
        $this->assertInstanceOf(SmtpOtpMailer::class, Services::otpMailer(false));

        $this->setTestEnv('MAIL_DRIVER', 'typo_driver');
        $this->expectException(RuntimeException::class);
        Services::otpMailer(false);
    }
}
