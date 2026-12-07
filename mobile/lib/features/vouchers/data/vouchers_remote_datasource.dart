import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

class VouchersRemoteDatasource {
  const VouchersRemoteDatasource(this._dio);

  final Dio _dio;

  Future<PaginatedOwnerVouchers> listOwnerVouchers({
    OwnerVoucherFilter status = OwnerVoucherFilter.all,
    String search = '',
    int page = 1,
    int perPage = 20,
  }) async {
    final trimmedQ = search.trim();
    final cappedQ =
        trimmedQ.length > 100 ? trimmedQ.substring(0, 100) : trimmedQ;

    final res = await _dio.get<dynamic>(
      '/admin/owner/vouchers',
      queryParameters: <String, dynamic>{
        'page': page < 1 ? 1 : page,
        'per_page': perPage.clamp(1, 50),
        'status': status.apiValue,
        if (cappedQ.isNotEmpty) 'q': cappedQ,
      },
    );
    return PaginatedOwnerVouchersModel.fromRootJson(_extractRootMap(res.data));
  }

  Future<OwnerVoucher> createVoucher(VoucherUpsertInput input) async {
    final res = await _dio.post<dynamic>(
      '/admin/owner/vouchers',
      data: input.toJson(),
    );
    return OwnerVoucherModel.fromJson(_extractDataMap(res.data));
  }

  Future<OwnerVoucher> updateVoucher({
    required int id,
    required VoucherUpsertInput input,
  }) async {
    final res = await _dio.put<dynamic>(
      '/admin/owner/vouchers/$id',
      data: input.toJson(),
    );
    return OwnerVoucherModel.fromJson(_extractDataMap(res.data));
  }

  Future<OwnerVoucher> toggleVoucher({
    required int id,
    required bool isActive,
  }) async {
    final res = await _dio.patch<dynamic>(
      '/admin/owner/vouchers/$id/toggle',
      data: <String, dynamic>{'is_active': isActive},
    );
    return OwnerVoucherModel.fromJson(_extractDataMap(res.data));
  }

  Map<String, dynamic> _extractRootMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return const <String, dynamic>{};
  }

  Map<String, dynamic> _extractDataMap(dynamic raw) {
    final root = _extractRootMap(raw);
    final data = root['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return root;
  }
}
