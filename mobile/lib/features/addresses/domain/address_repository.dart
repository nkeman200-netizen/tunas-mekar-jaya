import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

abstract interface class AddressRepository {
  Future<ApiResult<List<RegionItem>>> fetchProvinces();

  Future<ApiResult<List<RegionItem>>> fetchCities(int provinceId);

  Future<ApiResult<List<RegionItem>>> fetchSubdistricts(
    int cityId, {
    int? provinceId,
  });

  Future<ApiResult<List<UserAddress>>> listAddresses();

  Future<ApiResult<UserAddress>> getAddressById(int id);

  Future<ApiResult<UserAddress>> createAddress(AddressUpsertInput input);

  Future<ApiResult<UserAddress>> updateAddress(int id, AddressUpsertInput input);

  Future<ApiResult<UserAddress>> setDefaultAddress(int id);

  Future<ApiResult<void>> deleteAddress(int id);
}
