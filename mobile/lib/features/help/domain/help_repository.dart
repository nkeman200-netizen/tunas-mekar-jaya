import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';

abstract interface class HelpRepository {
  Future<ApiResult<StoreHelpInfo>> fetchStoreHelp();
}
