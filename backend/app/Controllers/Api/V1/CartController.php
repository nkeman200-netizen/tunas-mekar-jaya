<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class CartController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    public function index(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::cartService()->getCart($user->id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Keranjang belanja berhasil dimuat.', 200, ['self' => '/api/v1/cart']),
        );
    }

    public function addItem(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(
            [
                'product_id' => ['required', 'is_natural_no_zero'],
                'quantity'   => ['required', 'integer', 'greater_than[0]', 'less_than_equal_to[99]'],
            ],
            ['ints' => ['product_id', 'quantity']],
        );

        $data = Services::cartService()->addItem(
            $user->id,
            (int) $payload['product_id'],
            (int) $payload['quantity'],
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Produk berhasil ditambahkan ke keranjang.', 201, ['self' => '/api/v1/cart']),
        );
    }

    public function updateItem(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(
            [
                'quantity' => ['required', 'integer', 'greater_than[0]', 'less_than_equal_to[99]'],
            ],
            ['ints' => ['quantity']],
        );

        $data = Services::cartService()->updateItem(
            $user->id,
            (int) $id,
            (int) $payload['quantity'],
        );

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Kuantitas keranjang berhasil diperbarui.', 200, ['self' => '/api/v1/cart']),
        );
    }

    public function removeItem(int|string $id): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::cartService()->removeItem($user->id, (int) $id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Item berhasil dihapus dari keranjang.', 200, ['self' => '/api/v1/cart']),
        );
    }
}
