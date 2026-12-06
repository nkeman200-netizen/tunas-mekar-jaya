import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/help/data/help_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';

class HelpRepositoryImpl implements HelpRepository {
  const HelpRepositoryImpl(this._remoteDataSource);

  final HelpRemoteDataSource _remoteDataSource;

  @override
  Future<ApiResult<StoreHelpInfo>> fetchStoreHelp() {
    return guardApiCall(_remoteDataSource.fetchStoreHelp);
  }
}
