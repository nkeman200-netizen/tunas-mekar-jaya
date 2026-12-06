<?php

declare(strict_types=1);

namespace Tests\Feature;

use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\DatabaseTestTrait;
use CodeIgniter\Test\FeatureTestTrait;
use Config\Services;
use Tests\Support\AuthTestFixtureTrait;
use Tests\Support\FakeShippingRateGateway;

final class CartAndCheckoutApiTest extends CIUnitTestCase
{
    use FeatureTestTrait;
    use DatabaseTestTrait;
    use AuthTestFixtureTrait;

    protected $migrate     = true;
    protected $migrateOnce = false;
    protected $refresh     = true;
    protected $namespace   = 'App';

    private FakeShippingRateGateway $fakeShippingGateway;

    protected function setUp(): void
    {
        parent::setUp();
        $this->initAuthTestEnvironment();

        $this->fakeShippingGateway = new FakeShippingRateGateway();
        Services::injectMock('shippingRateGateway', $this->fakeShippingGateway);
        Services::resetSingle('cartService');
        Services::resetSingle('shippingRateService');
        Services::resetSingle('checkoutService');
    }

    protected function tearDown(): void
    {
        Services::resetSingle('shippingRateGateway');
        Services::resetSingle('cartService');
        Services::resetSingle('shippingRateService');
        Services::resetSingle('checkoutService');
        $this->restoreAuthTestEnvironment();
        parent::tearDown();
    }

    public function testCartShippingAndCheckoutRejectGuest401AndAdminRoles403(): void
    {
        $this->getJson('/api/v1/cart')->assertStatus(401);
        $this->postJson('/api/v1/cart/items', ['product_id' => 1, 'quantity' => 1])->assertStatus(401);
        $this->postJson('/api/v1/shipping/rates', [])->assertStatus(401);
        $this->postJson('/api/v1/checkout', [])->assertStatus(401);

        foreach (['staff', 'owner'] as $role) {
            $admin = $this->createUserFixture(['role' => $role]);
            $hdr   = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($admin)];

            $this->getJson('/api/v1/cart', $hdr)->assertStatus(403);
            $this->postJson('/api/v1/cart/items', ['product_id' => 1, 'quantity' => 1], $hdr)->assertStatus(403);
            $this->postJson('/api/v1/shipping/rates', ['address_id' => 1, 'mode' => 'buy_now', 'product_id' => 1, 'quantity' => 1], $hdr)->assertStatus(403);
            $this->postJson('/api/v1/checkout', ['mode' => 'buy_now', 'product_id' => 1, 'quantity' => 1, 'fulfillment_method' => 'pickup'], $hdr)->assertStatus(403);
        }
    }

    public function testCartCrudStockGuardAndAntiIdor(): void
    {
        $customerA = $this->createUserFixture(['role' => 'customer']);
        $customerB = $this->createUserFixture(['role' => 'customer']);
        $hdrA      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customerA)];
        $hdrB      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customerB)];

        $plantId = $this->seedProduct('Monstera Thai Constellation', 250000, 3, 800, 1);

        // Tambah 2 unit ke keranjang (stok tidak berkurang per RULE-5)
        $addRes = $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 2], $hdrA);
        $addRes->assertStatus(201);
        $cartData = $this->decodeJsonResponse($addRes)['data'];
        $this->assertSame(2, $cartData['total_quantity']);
        $this->assertSame(500000, $cartData['subtotal']);
        $cartItemId = $cartData['items'][0]['id'];

        // Pastikan stok produk di DB masih utuh 3
        $stockRow = $this->db->table('products')->where('id', $plantId)->get()->getRowArray();
        $this->assertSame(3, (int) $stockRow['stock']);

        // Tambah 2 lagi (total 4 > stok 3) ditolak 409 INSUFFICIENT_STOCK
        $overflowRes = $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 2], $hdrA);
        $overflowRes->assertStatus(409);
        $this->assertSame('INSUFFICIENT_STOCK', $this->decodeJsonResponse($overflowRes)['code']);

        // Update kuantitas ke 3 berhasil
        $updateRes = $this->putJson('/api/v1/cart/items/' . $cartItemId, ['quantity' => 3], $hdrA);
        $updateRes->assertStatus(200);
        $this->assertSame(3, $this->decodeJsonResponse($updateRes)['data']['total_quantity']);

        // Anti-IDOR: Customer B tidak bisa ubah/hapus item milik Customer A
        $this->putJson('/api/v1/cart/items/' . $cartItemId, ['quantity' => 1], $hdrB)->assertStatus(404);
        $this->deleteJson('/api/v1/cart/items/' . $cartItemId, $hdrB)->assertStatus(404);

        // Hapus item milik sendiri berhasil
        $delRes = $this->deleteJson('/api/v1/cart/items/' . $cartItemId, $hdrA);
        $delRes->assertStatus(200);
        $this->assertSame(0, $this->decodeJsonResponse($delRes)['data']['total_quantity']);
    }

    public function testShippingRatesComputesWeightProtectiveFeeAndCallsGateway(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $this->seedStoreSettings(originSubdistrictId: 1234, protectiveFee: 10000);
        $addressId = $this->seedUserAddress((int) $customer['id'], subdistrictId: 5678);

        $plantId = $this->seedProduct('Calathea Orbifolia', 120000, 5, 700, 1);
        $potId   = $this->seedProduct('Pot Terakota 20cm', 45000, 10, 500, 0);

        $add1 = $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 2], $hdr);
        $add2 = $this->postJson('/api/v1/cart/items', ['product_id' => $potId, 'quantity' => 1], $hdr);
        $cart = $this->decodeJsonResponse($add2)['data'];
        $ids  = array_map(static fn (array $item): int => $item['id'], $cart['items']);

        $res = $this->postJson('/api/v1/shipping/rates', [
            'address_id'    => $addressId,
            'mode'          => 'cart',
            'cart_item_ids' => $ids,
            'couriers'      => ['jne', 'jnt'],
        ], $hdr);

        $res->assertStatus(200);
        $data = $this->decodeJsonResponse($res)['data'];

        // Berat = (700 * 2) + (500 * 1) = 1900 gram
        // Kemasan protektif = 10000 * 2 (hanya tanaman hidup, pot biasa Rp0) = 20000
        $this->assertSame(1234, $data['origin_subdistrict_id']);
        $this->assertSame(5678, $data['destination_subdistrict_id']);
        $this->assertSame(1900, $data['total_weight_grams']);
        $this->assertSame(2, $data['protective_packaging_unit_count']);
        $this->assertSame(20000, $data['protective_packaging_fee']);
        $this->assertCount(3, $data['rates']);
        $this->assertSame('jne', $data['rates'][0]['courier_code']);
        $this->assertSame(18000, $data['rates'][0]['cost']);
    }

    public function testCheckoutPartialCartExpeditionLocksStockAndPreservesUncheckedItems(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $this->seedStoreSettings(originSubdistrictId: 1234, protectiveFee: 7500);
        $addressId = $this->seedUserAddress((int) $customer['id'], subdistrictId: 5678);

        $plantId = $this->seedProduct('Anthurium Clarinervium', 180000, 4, 600, 1);
        $pupukId = $this->seedProduct('Pupuk Organik Cair', 35000, 8, 400, 0);

        $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 2], $hdr)->assertStatus(201);
        $cartRes = $this->postJson('/api/v1/cart/items', ['product_id' => $pupukId, 'quantity' => 1], $hdr);
        $cart    = $this->decodeJsonResponse($cartRes)['data']['items'];

        $plantCartItemId = null;
        foreach ($cart as $item) {
            if ($item['product_id'] === $plantId) {
                $plantCartItemId = $item['id'];
            }
        }
        $this->assertNotNull($plantCartItemId);

        // Checkout parsial hanya memilih tanaman (pupuk tetap di keranjang)
        $res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'cart',
            'cart_item_ids'      => [$plantCartItemId],
            'fulfillment_method' => 'expedition',
            'address_id'         => $addressId,
            'courier_code'       => 'jne',
            'courier_service'    => 'REG',
            'handling_notes'     => 'Taruh di teras teduh',
        ], $hdr);

        $res->assertStatus(201);
        $order = $this->decodeJsonResponse($res)['data'];

        $this->assertSame('expedition', $order['fulfillment_method']);
        $this->assertSame('pending_payment', $order['status']);
        $this->assertSame('unpaid', $order['payment_status']);
        $this->assertSame(360000, $order['subtotal']);
        $this->assertSame(18000, $order['shipping_cost']);
        $this->assertSame(15000, $order['protective_packaging_fee']); // 7500 * 2
        $this->assertSame(393000, $order['total_amount']);
        $this->assertSame('JNE', $order['courier_name']);
        $this->assertSame('REG', $order['courier_service']);
        $this->assertSame('Taruh di teras teduh', $order['handling_notes']);
        $this->assertNotEmpty($order['expires_at']);
        $this->assertCount(1, $order['items']);

        // Stok tanaman berkurang 4 -> 2; stok pupuk tetap 8
        $plantRow = $this->db->table('products')->where('id', $plantId)->get()->getRowArray();
        $pupukRow = $this->db->table('products')->where('id', $pupukId)->get()->getRowArray();
        $this->assertSame(2, (int) $plantRow['stock']);
        $this->assertSame(8, (int) $pupukRow['stock']);

        // Keranjang masih menyisakan pupuk yang tidak dicentang
        $remainingCart = $this->decodeJsonResponse($this->getJson('/api/v1/cart', $hdr))['data'];
        $this->assertSame(1, $remainingCart['total_items']);
        $this->assertSame($pupukId, $remainingCart['items'][0]['product_id']);
    }

    public function testCheckoutBuyNowPickupZeroFeesAndDoesNotTouchCart(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $this->seedStoreSettings(originSubdistrictId: 1234, protectiveFee: 10000);
        $cartProductId = $this->seedProduct('Sekam Bakar 2kg', 25000, 10, 2000, 0);
        $buyNowPlantId = $this->seedProduct('Ficus Lyrata Pot Besar', 320000, 2, 3000, 1);

        $this->postJson('/api/v1/cart/items', ['product_id' => $cartProductId, 'quantity' => 1], $hdr)->assertStatus(201);

        $res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $buyNowPlantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
            'handling_notes'     => 'Ambil sore jam 16.00',
        ], $hdr);

        $res->assertStatus(201);
        $order = $this->decodeJsonResponse($res)['data'];

        // RULE-4: Pickup -> shipping_cost = 0, protective_packaging_fee = 0
        $this->assertSame('pickup', $order['fulfillment_method']);
        $this->assertSame(320000, $order['subtotal']);
        $this->assertSame(0, $order['shipping_cost']);
        $this->assertSame(0, $order['protective_packaging_fee']);
        $this->assertSame(320000, $order['total_amount']);

        // Stok Ficus Lyrata berkurang 2 -> 1
        $plantRow = $this->db->table('products')->where('id', $buyNowPlantId)->get()->getRowArray();
        $this->assertSame(1, (int) $plantRow['stock']);

        // Keranjang tidak tersentuh
        $cartAfter = $this->decodeJsonResponse($this->getJson('/api/v1/cart', $hdr))['data'];
        $this->assertSame(1, $cartAfter['total_items']);
        $this->assertSame($cartProductId, $cartAfter['items'][0]['product_id']);
    }

    public function testCheckoutRollsBackAtomicallyOnInsufficientStockAndRejectsCod(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $plantId = $this->seedProduct('Philodendron Spiritus Sancti', 950000, 1, 500, 1);

        // RULE-3: COD ditolak 422
        $codRes = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'cod',
        ], $hdr);
        $codRes->assertStatus(422);

        // Beli melebihi stok -> 409 INSUFFICIENT_STOCK & tidak ada order terbuat
        $res = $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 2,
            'fulfillment_method' => 'pickup',
        ], $hdr);
        $res->assertStatus(409);
        $this->assertSame('INSUFFICIENT_STOCK', $this->decodeJsonResponse($res)['code']);

        $this->assertSame(0, $this->db->table('orders')->countAllResults());
        $plantRow = $this->db->table('products')->where('id', $plantId)->get()->getRowArray();
        $this->assertSame(1, (int) $plantRow['stock']);
    }

    public function testStrictValidationRejectsNestedCouriersNonIntCartIdsExcessQuantityAndInactiveCategory(): void
    {
        $customer = $this->createUserFixture(['role' => 'customer']);
        $hdr      = ['Authorization' => 'Bearer ' . $this->issueJwtForUserRow($customer)];

        $this->seedStoreSettings(originSubdistrictId: 1234, protectiveFee: 5000);
        $addressId = $this->seedUserAddress((int) $customer['id'], subdistrictId: 5678);
        $plantId   = $this->seedProduct('Aglaonema Red Sumatra', 150000, 10, 500, 1);

        // 1. Nested array couriers -> 422 (anti HTTP 500 Array to string conversion)
        $this->postJson('/api/v1/shipping/rates', [
            'address_id' => $addressId,
            'mode'       => 'buy_now',
            'product_id' => $plantId,
            'quantity'   => 1,
            'couriers'   => [['jne']],
        ], $hdr)->assertStatus(422);

        // 2. Non-int cart_item_ids -> 422
        $this->postJson('/api/v1/shipping/rates', [
            'address_id'    => $addressId,
            'mode'          => 'cart',
            'cart_item_ids' => [['evil' => 1]],
        ], $hdr)->assertStatus(422);

        // 3. Quantity > 99 -> 422 (anti integer overflow berat)
        $this->postJson('/api/v1/shipping/rates', [
            'address_id' => $addressId,
            'mode'       => 'buy_now',
            'product_id' => $plantId,
            'quantity'   => 100,
        ], $hdr)->assertStatus(422);

        $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 100,
            'fulfillment_method' => 'pickup',
        ], $hdr)->assertStatus(422);

        // 4. Produk dengan kategori nonaktif -> ditolak di cart & checkout
        $catId = (int) $this->db->table('products')->where('id', $plantId)->get()->getRowArray()['category_id'];
        $this->db->table('categories')->where('id', $catId)->update(['is_active' => 0]);

        $this->postJson('/api/v1/cart/items', ['product_id' => $plantId, 'quantity' => 1], $hdr)->assertStatus(404);
        $this->postJson('/api/v1/checkout', [
            'mode'               => 'buy_now',
            'product_id'         => $plantId,
            'quantity'           => 1,
            'fulfillment_method' => 'pickup',
        ], $hdr)->assertStatus(409);
    }

    private function seedProduct(
        string $name,
        int $price,
        int $stock,
        int $weightGrams,
        int $butuhKemasan,
    ): int {
        $now = gmdate('Y-m-d H:i:s');
        $cat = $this->db->table('categories')->limit(1)->get()->getRowArray();
        if ($cat === null) {
            $this->db->table('categories')->insert([
                'name'       => 'Tanaman Hias',
                'slug'       => 'tanaman-hias',
                'is_active'  => 1,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
            $categoryId = (int) $this->db->insertID();
        } else {
            $categoryId = (int) $cat['id'];
        }

        $slug = strtolower(preg_replace('/[^a-z0-9]+/i', '-', $name) ?? 'produk') . '-' . random_int(100, 999);
        $this->db->table('products')->insert([
            'category_id'             => $categoryId,
            'name'                    => $name,
            'slug'                    => $slug,
            'description'             => 'Deskripsi ' . $name,
            'price'                   => $price,
            'stock'                   => $stock,
            'weight_grams'            => $weightGrams,
            'butuh_kemasan_protektif' => $butuhKemasan,
            'is_active'               => 1,
            'created_at'              => $now,
            'updated_at'              => $now,
        ]);

        return (int) $this->db->insertID();
    }

    private function seedStoreSettings(int $originSubdistrictId, int $protectiveFee): void
    {
        $now = gmdate('Y-m-d H:i:s');
        $row = $this->db->table('store_settings')->where('id', 1)->get()->getRowArray();
        if ($row === null) {
            $this->db->table('store_settings')->insert([
                'id'                       => 1,
                'store_name'               => 'Tunas Mekar Jaya',
                'origin_province_id'       => 10,
                'origin_city_id'           => 101,
                'origin_subdistrict_id'    => $originSubdistrictId,
                'origin_label'             => 'Cilacap Tengah, Cilacap',
                'protective_packaging_fee' => $protectiveFee,
                'whatsapp_number'          => '6281234567890',
                'store_address'            => 'Jl. Kebon Raya No. 5, Cilacap',
                'created_at'               => $now,
                'updated_at'               => $now,
            ]);
        } else {
            $this->db->table('store_settings')->where('id', 1)->update([
                'origin_subdistrict_id'    => $originSubdistrictId,
                'protective_packaging_fee' => $protectiveFee,
                'updated_at'               => $now,
            ]);
        }
    }

    private function seedUserAddress(int $userId, int $subdistrictId): int
    {
        $now = gmdate('Y-m-d H:i:s');
        $this->db->table('user_addresses')->insert([
            'user_id'          => $userId,
            'label'            => 'Rumah',
            'recipient_name'   => 'Rina Sari',
            'recipient_phone'  => '081234567890',
            'province_id'      => 10,
            'province_name'    => 'Jawa Tengah',
            'city_id'          => 105,
            'city_name'        => 'Banyumas',
            'subdistrict_id'   => $subdistrictId,
            'subdistrict_name' => 'Purwokerto Utara',
            'postal_code'      => '53122',
            'full_address'     => 'Jl. HR Bunyamin No. 12',
            'handling_notes'   => 'Hubungi sebelum tiba',
            'is_default'       => 1,
            'created_at'       => $now,
            'updated_at'       => $now,
        ]);

        return (int) $this->db->insertID();
    }

    /**
     * @param array<string, string> $headers
     */
    private function deleteJson(string $path, array $headers = []): \CodeIgniter\Test\TestResponse
    {
        return $this->withHeaders(array_merge(['Accept' => 'application/json'], $headers))
            ->withBody('')
            ->call('DELETE', $path);
    }
}
