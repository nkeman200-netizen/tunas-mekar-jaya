import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/region_item_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';

class AddressRemoteDataSource {
  const AddressRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<RegionItemModel>> fetchProvinces() async {
    final response = await _dio.get<Map<String, dynamic>>('/regions/provinces');
    return _parseRegionList(response.data, '/regions/provinces');
  }

  Future<List<RegionItemModel>> fetchCities(int provinceId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/regions/cities',
      queryParameters: {'province_id': provinceId},
    );
    return _parseRegionList(response.data, '/regions/cities');
  }

  Future<List<RegionItemModel>> fetchSubdistricts(
    int cityId, {
    int? provinceId,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/regions/subdistricts',
      queryParameters: {
        'city_id': cityId,
        'province_id': ?provinceId,
      },
    );
    return _parseRegionList(response.data, '/regions/subdistricts');
  }

  Future<List<UserAddressModel>> listAddresses() async {
    final response = await _dio.get<Map<String, dynamic>>('/addresses');
    final rawList = response.data?['data'];
    if (rawList is! List) {
      throw const FormatException('Respons /addresses tidak memuat array data.');
    }

    return rawList.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Item daftar alamat bukan objek JSON.');
      }
      return UserAddressModel.fromJson(item);
    }).toList();
  }

  Future<UserAddressModel> getAddressById(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/addresses/$id');
    return _parseSingleAddress(response.data, '/addresses/$id');
  }

  Future<UserAddressModel> createAddress(AddressUpsertInput input) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/addresses',
      data: input.toJson(),
    );
    return _parseSingleAddress(response.data, 'POST /addresses');
  }

  Future<UserAddressModel> updateAddress(int id, AddressUpsertInput input) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/addresses/$id',
      data: input.toJson(),
    );
    return _parseSingleAddress(response.data, 'PUT /addresses/$id');
  }

  Future<UserAddressModel> setDefaultAddress(int id) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/addresses/$id/default',
    );
    return _parseSingleAddress(response.data, 'PATCH /addresses/$id/default');
  }

  Future<void> deleteAddress(int id) async {
    await _dio.delete<Map<String, dynamic>>('/addresses/$id');
  }

  List<RegionItemModel> _parseRegionList(Map<String, dynamic>? body, String endpoint) {
    final rawList = body?['data'];
    if (rawList is! List) {
      throw FormatException('Respons $endpoint tidak memuat array data.');
    }

    return rawList.map((item) {
      if (item is! Map<String, dynamic>) {
        throw FormatException('Item wilayah dari $endpoint bukan objek JSON.');
      }
      return RegionItemModel.fromJson(item);
    }).toList();
  }

  UserAddressModel _parseSingleAddress(Map<String, dynamic>? body, String endpoint) {
    final data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw FormatException('Respons $endpoint tidak memuat objek alamat.');
    }
    return UserAddressModel.fromJson(data);
  }
}
