<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Database\Seeds\DatabaseSeeder;
use App\Database\Seeds\UserSeeder;
use App\Models\PasswordResetTokenModel;
use App\Models\ProductModel;
use App\Models\RefreshTokenModel;
use App\Models\UserModel;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use Config\Services;
use RuntimeException;

final class CoreMigrationSeederTest extends CIUnitTestCase
{
    use DatabaseTestTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private ?string $previousSeedPassword = null;

    protected function setUp(): void
    {
        parent::setUp();

        $existing = getenv('SEED_DEFAULT_PASSWORD');
        $this->previousSeedPassword = $existing === false ? null : $existing;
    }

    protected function tearDown(): void
    {
        if ($this->previousSeedPassword === null) {
            putenv('SEED_DEFAULT_PASSWORD');
            unset($_ENV['SEED_DEFAULT_PASSWORD'], $_SERVER['SEED_DEFAULT_PASSWORD']);
        } else {
            putenv('SEED_DEFAULT_PASSWORD=' . $this->previousSeedPassword);
            $_ENV['SEED_DEFAULT_PASSWORD']    = $this->previousSeedPassword;
            $_SERVER['SEED_DEFAULT_PASSWORD'] = $this->previousSeedPassword;
        }

        parent::tearDown();
    }

    private function setSeedPassword(string $password): void
    {
        putenv('SEED_DEFAULT_PASSWORD=' . $password);
        $_ENV['SEED_DEFAULT_PASSWORD']    = $password;
        $_SERVER['SEED_DEFAULT_PASSWORD'] = $password;
    }

    public function testDatabaseConnectionUsesIsolatedTestDatabase(): void
    {
        $db = db_connect();

        $this->assertSame('tunas_mekar_jaya_test', $db->getDatabase());
    }

    public function testCoreMigrationsCreateAllSixTablesAndCriticalColumns(): void
    {
        $db = db_connect();

        $expectedTables = [
            'users',
            'refresh_tokens',
            'password_reset_tokens',
            'store_settings',
            'categories',
            'products',
            'product_images',
            'region_cache',
            'user_addresses',
        ];

        foreach ($expectedTables as $table) {
            $this->assertTrue($db->tableExists($table), "Tabel wajib '{$table}' tidak ditemukan.");
        }

        $this->assertTrue($db->fieldExists('role', 'users'));
        $this->assertTrue($db->fieldExists('password_hash', 'users'));
        $this->assertTrue($db->fieldExists('token_version', 'users'));
        $this->assertTrue($db->fieldExists('token_hash', 'refresh_tokens'));
        $this->assertTrue($db->fieldExists('otp_hash', 'password_reset_tokens'));
        $this->assertTrue($db->fieldExists('attempts', 'password_reset_tokens'));
        $this->assertTrue($db->fieldExists('protective_packaging_fee', 'store_settings'));
        $this->assertTrue($db->fieldExists('butuh_kemasan_protektif', 'products'));
        $this->assertTrue($db->fieldExists('deleted_at', 'products'));

        // Pastikan kolom biologis products nullable untuk produk non-tanaman (pupuk/pot/media)
        $fieldsByName = [];
        foreach ($db->getFieldData('products') as $field) {
            $fieldsByName[$field->name] = $field;
        }

        foreach (['pot_size', 'leaf_condition', 'growing_medium', 'care_tips'] as $bioColumn) {
            $this->assertArrayHasKey($bioColumn, $fieldsByName);
            $this->assertTrue((bool) $fieldsByName[$bioColumn]->nullable, "Kolom '{$bioColumn}' harus NULLABLE.");
        }
    }

    public function testMigrationsSupportCleanRollbackAndReMigrate(): void
    {
        $migrations = Services::migrations();
        $migrations->setNamespace('App');

        $this->assertTrue($migrations->regress(0, 'tests'));
        $this->assertFalse(db_connect()->tableExists('products'));
        $this->assertFalse(db_connect()->tableExists('password_reset_tokens'));

        $this->assertTrue($migrations->latest('tests'));
        db_connect()->resetDataCache();
        $this->assertTrue(db_connect()->tableExists('products'));
        $this->assertTrue(db_connect()->tableExists('product_images'));
        $this->assertTrue(db_connect()->tableExists('password_reset_tokens'));
        $this->assertTrue(db_connect()->tableExists('region_cache'));
        $this->assertTrue(db_connect()->tableExists('user_addresses'));
        $this->assertTrue(db_connect()->fieldExists('token_version', 'users'));
    }

    public function testUserSeederFailsClosedWhenPasswordMissingOrTooShort(): void
    {
        $this->setSeedPassword('');

        $this->expectException(RuntimeException::class);
        $this->seed(UserSeeder::class);
    }

    public function testUserSeederRejectsShortPassword(): void
    {
        $this->setSeedPassword('short123');

        $this->expectException(RuntimeException::class);
        $this->seed(UserSeeder::class);
    }

    public function testDatabaseSeederIsIdempotentAndHashesPasswords(): void
    {
        $testPassword = 'TunasMekarTest#2026!';
        $this->setSeedPassword($testPassword);

        // Jalankan 2x berturut-turut untuk memverifikasi idempotensi penuh
        $this->seed(DatabaseSeeder::class);
        $this->seed(DatabaseSeeder::class);

        $userModel    = new UserModel();
        $productModel = new ProductModel();

        $owner = $userModel->where('email', 'owner@tunasmekarjaya.local')->first();
        $staff = $userModel->where('email', 'staff@tunasmekarjaya.local')->first();

        $this->assertNotNull($owner);
        $this->assertNotNull($staff);
        $this->assertSame('owner', $owner['role']);
        $this->assertSame('staff', $staff['role']);
        $this->assertNotSame($testPassword, $owner['password_hash']);
        $this->assertTrue(password_verify($testPassword, $owner['password_hash']));
        $this->assertTrue(password_verify($testPassword, $staff['password_hash']));

        $initialUserCount    = db_connect()->table('users')->countAllResults();
        $initialProductCount = db_connect()->table('products')->countAllResults();
        $storeSettingsCount  = db_connect()->table('store_settings')->countAllResults();

        $this->assertSame(2, $initialUserCount);
        $this->assertSame(1, $storeSettingsCount);
        $this->assertGreaterThanOrEqual(3, $initialProductCount);

        // Pastikan ada minimal 1 produk butuh kemasan protektif dan 1 non-tanaman (RULE-4)
        $protectedCount    = db_connect()->table('products')->where('butuh_kemasan_protektif', 1)->countAllResults();
        $nonProtectedCount = db_connect()->table('products')->where('butuh_kemasan_protektif', 0)->countAllResults();
        $this->assertGreaterThanOrEqual(1, $protectedCount);
        $this->assertGreaterThanOrEqual(1, $nonProtectedCount);

        // Soft-delete satu produk lalu jalankan seeder lagi: tidak boleh crash Duplicate Entry
        $firstProduct = $productModel->first();
        $this->assertNotNull($firstProduct);
        $productModel->delete($firstProduct['id']);

        $this->seed(DatabaseSeeder::class);
        $this->assertSame($initialProductCount, db_connect()->table('products')->countAllResults());
    }

    public function testRefreshTokenModelInsertsWithoutUpdatedAtColumn(): void
    {
        $this->setSeedPassword('TunasMekarTest#2026!');
        $this->seed(UserSeeder::class);

        $owner = (new UserModel())->where('email', 'owner@tunasmekarjaya.local')->first();
        $this->assertNotNull($owner);

        $refreshTokenModel = new RefreshTokenModel();
        $insertedId        = $refreshTokenModel->insert([
            'user_id'    => $owner['id'],
            'token_hash' => hash('sha256', 'sample-refresh-token-value'),
            'expires_at' => date('Y-m-d H:i:s', time() + 3600),
            'revoked_at' => null,
        ]);

        $this->assertIsInt($insertedId);
        $this->assertGreaterThan(0, $insertedId);

        $otpModel  = new PasswordResetTokenModel();
        $otpRowId  = $otpModel->insert([
            'user_id'    => $owner['id'],
            'otp_hash'   => hash('sha256', '123456'),
            'attempts'   => 0,
            'expires_at' => date('Y-m-d H:i:s', time() + 600),
            'used_at'    => null,
        ]);

        $this->assertIsInt($otpRowId);
        $this->assertGreaterThan(0, $otpRowId);
    }
}
