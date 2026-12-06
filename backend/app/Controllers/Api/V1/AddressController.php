<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use App\Traits\JsonRequestValidationTrait;
use App\Validation\AddressValidationRules;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class AddressController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;
    use JsonRequestValidationTrait;

    private const ADDRESS_TYPE_SPEC = [
        'trimStrings'     => ['recipient_name', 'recipient_phone', 'full_address'],
        'nullableStrings' => ['label', 'postal_code', 'handling_notes'],
        'ints'            => ['province_id', 'city_id', 'subdistrict_id'],
        'bools'           => ['is_default'],
    ];

    public function index(): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::addressService()->listForUser($user->id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Daftar alamat berhasil dimuat.', 200, ['self' => '/api/v1/addresses']),
        );
    }

    public function create(): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(AddressValidationRules::upsert(), self::ADDRESS_TYPE_SPEC);
        $data    = Services::addressService()->create($user->id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Alamat berhasil ditambahkan.', 201, ['self' => '/api/v1/addresses/' . $data['id']]),
        );
    }

    public function show(int|string $id): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::addressService()->findForUser($user->id, (int) $id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Detail alamat berhasil dimuat.', 200, ['self' => '/api/v1/addresses/' . $data['id']]),
        );
    }

    public function update(int|string $id): ResponseInterface
    {
        $user    = $this->requireAuthenticatedUser();
        $payload = $this->validatedJsonPayload(AddressValidationRules::upsert(), self::ADDRESS_TYPE_SPEC);
        $data    = Services::addressService()->update($user->id, (int) $id, $payload);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Alamat berhasil diperbarui.', 200, ['self' => '/api/v1/addresses/' . $data['id']]),
        );
    }

    public function delete(int|string $id): ResponseInterface
    {
        $user      = $this->requireAuthenticatedUser();
        $addressId = (int) $id;
        Services::addressService()->delete($user->id, $addressId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(null, 'Alamat berhasil dihapus.', 200, ['self' => '/api/v1/addresses/' . $addressId]),
        );
    }

    public function setDefault(int|string $id): ResponseInterface
    {
        $user = $this->requireAuthenticatedUser();
        $data = Services::addressService()->setDefault($user->id, (int) $id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess($data, 'Alamat utama berhasil diperbarui.', 200, ['self' => '/api/v1/addresses/' . $data['id']]),
        );
    }
}
