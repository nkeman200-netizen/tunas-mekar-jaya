import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/help/data/store_help_model.dart';

class HelpRemoteDataSource {
  const HelpRemoteDataSource(this._dio);

  final Dio _dio;

  Future<StoreHelpModel> fetchStoreHelp() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/store/help',
      options: Options(extra: const {'skipAuth': true}),
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons /store/help tidak memiliki objek data.');
    }
    return StoreHelpModel.fromJson(data);
  }
}
