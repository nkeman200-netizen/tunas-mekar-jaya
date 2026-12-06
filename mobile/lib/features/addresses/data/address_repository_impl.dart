import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/address_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

class AddressRepositoryImpl implements AddressRepository {
  const AddressRepositoryImpl(this._remoteDataSource);

  final AddressRemoteDataSource _remoteDataSource;

  @override
  Future<ApiResult<List<RegionItem>>> fetchProvinces() {
    return guardApiCall(_remoteDataSource.fetchProvinces);
  }

  @override
  Future<ApiResult<List<RegionItem>>> fetchCities(int provinceId) {
    return guardApiCall(() => _remoteDataSource.fetchCities(provinceId));
  }

  @override
  Future<ApiResult<List<RegionItem>>> fetchSubdistricts(
    int cityId, {
    int? provinceId,
  }) {
    return guardApiCall(
      () => _remoteDataSource.fetchSubdistricts(cityId, provinceId: provinceId),
    );
  }

  @override
  Future<ApiResult<List<UserAddress>>> listAddresses() {
    return guardApiCall(_remoteDataSource.listAddresses);
  }

  @override
  Future<ApiResult<UserAddress>> getAddressById(int id) {
    return guardApiCall(() => _remoteDataSource.getAddressById(id));
  }

  @override
  Future<ApiResult<UserAddress>> createAddress(AddressUpsertInput input) {
    return guardApiCall(() => _remoteDataSource.createAddress(input));
  }

  @override
  Future<ApiResult<UserAddress>> updateAddress(int id, AddressUpsertInput input) {
    return guardApiCall(() => _remoteDataSource.updateAddress(id, input));
  }

  @override
  Future<ApiResult<UserAddress>> setDefaultAddress(int id) {
    return guardApiCall(() => _remoteDataSource.setDefaultAddress(id));
  }

  @override
  Future<ApiResult<void>> deleteAddress(int id) {
    return guardApiCall(() => _remoteDataSource.deleteAddress(id));
  }
}
