import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_models.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

class NotificationsRemoteDatasource {
  const NotificationsRemoteDatasource(this._dio);

  final Dio _dio;

  Future<DeviceTokenStatus> registerDeviceToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  }) async {
    final body = <String, dynamic>{
      'token': token,
      'platform': platform,
    };
    if (deviceName != null && deviceName.trim().isNotEmpty) {
      body['device_name'] = deviceName.trim();
    }

    final res = await _dio.post<dynamic>('/device-tokens', data: body);
    return DeviceTokenStatusModel.fromJson(_extractDataMap(res.data));
  }

  Future<bool> deactivateDeviceToken(String token) async {
    final res = await _dio.delete<dynamic>(
      '/device-tokens',
      data: <String, dynamic>{'token': token},
      options: Options(
        extra: <String, dynamic>{
          'skipAuthRefresh': true,
          'skipSessionExpiryNotify': true,
        },
      ),
    );
    final data = _extractDataMap(res.data);
    return (data['deactivated'] as bool?) ?? false;
  }

  Future<PaginatedNotifications> fetchNotifications({
    int page = 1,
    int perPage = 20,
    bool unreadOnly = false,
  }) async {
    final res = await _dio.get<dynamic>(
      '/notifications',
      queryParameters: <String, dynamic>{
        'page': page < 1 ? 1 : page,
        'per_page': perPage.clamp(1, 50),
        if (unreadOnly) 'unread_only': '1',
      },
    );
    return PaginatedNotificationsModel.fromJson(_extractRootMap(res.data));
  }

  Future<int> fetchUnreadCount() async {
    final res = await _dio.get<dynamic>('/notifications/unread-count');
    final data = _extractDataMap(res.data);
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<NotificationMarkReadResult> markAsRead(int notificationId) async {
    final res = await _dio.patch<dynamic>('/notifications/$notificationId/read');
    return NotificationMarkReadResultModel.fromJson(_extractDataMap(res.data));
  }

  Future<NotificationMarkAllReadResult> markAllAsRead() async {
    final res = await _dio.patch<dynamic>('/notifications/read-all');
    return NotificationMarkAllReadResultModel.fromJson(_extractDataMap(res.data));
  }

  Map<String, dynamic> _extractRootMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    throw const FormatException('Respons server tidak valid.');
  }

  Map<String, dynamic> _extractDataMap(dynamic raw) {
    final root = _extractRootMap(raw);
    final data = root['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const FormatException('Payload data server tidak valid.');
  }
}
