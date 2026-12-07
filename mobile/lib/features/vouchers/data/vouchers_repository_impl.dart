import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';

class VouchersRepositoryImpl implements VouchersRepository {
  const VouchersRepositoryImpl(this._remote);

  final VouchersRemoteDatasource _remote;

  @override
  Future<ApiResult<PaginatedOwnerVouchers>> listOwnerVouchers({
    OwnerVoucherFilter status = OwnerVoucherFilter.all,
    String search = '',
    int page = 1,
    int perPage = 20,
  }) {
    return guardApiCall(
      () => _remote.listOwnerVouchers(
        status: status,
        search: search,
        page: page,
        perPage: perPage,
      ),
    );
  }

  @override
  Future<ApiResult<OwnerVoucher>> createVoucher(VoucherUpsertInput input) {
    return guardApiCall(() => _remote.createVoucher(input));
  }

  @override
  Future<ApiResult<OwnerVoucher>> updateVoucher({
    required int id,
    required VoucherUpsertInput input,
  }) {
    return guardApiCall(() => _remote.updateVoucher(id: id, input: input));
  }

  @override
  Future<ApiResult<OwnerVoucher>> toggleVoucher({
    required int id,
    required bool isActive,
  }) {
    return guardApiCall(() => _remote.toggleVoucher(id: id, isActive: isActive));
  }
}
