import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';

abstract interface class VouchersRepository {
  Future<ApiResult<PaginatedOwnerVouchers>> listOwnerVouchers({
    OwnerVoucherFilter status = OwnerVoucherFilter.all,
    String search = '',
    int page = 1,
    int perPage = 20,
  });

  Future<ApiResult<OwnerVoucher>> createVoucher(VoucherUpsertInput input);

  Future<ApiResult<OwnerVoucher>> updateVoucher({
    required int id,
    required VoucherUpsertInput input,
  });

  Future<ApiResult<OwnerVoucher>> toggleVoucher({
    required int id,
    required bool isActive,
  });
}
