import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

abstract class NotificationsRepository {
  Future<ApiResult<DeviceTokenStatus>> registerDeviceToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  });

  Future<ApiResult<bool>> deactivateDeviceToken(String token);

  Future<ApiResult<PaginatedNotifications>> fetchNotifications({
    int page = 1,
    int perPage = 20,
    bool unreadOnly = false,
  });

  Future<ApiResult<int>> fetchUnreadCount();

  Future<ApiResult<NotificationMarkReadResult>> markAsRead(int notificationId);

  Future<ApiResult<NotificationMarkAllReadResult>> markAllAsRead();
}
