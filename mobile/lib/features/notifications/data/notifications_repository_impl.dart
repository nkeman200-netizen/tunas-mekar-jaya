import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/notifications/data/notifications_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  const NotificationsRepositoryImpl(this._remote);

  final NotificationsRemoteDatasource _remote;

  @override
  Future<ApiResult<DeviceTokenStatus>> registerDeviceToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  }) =>
      guardApiCall(
        () => _remote.registerDeviceToken(
          token: token,
          platform: platform,
          deviceName: deviceName,
        ),
      );

  @override
  Future<ApiResult<bool>> deactivateDeviceToken(String token) =>
      guardApiCall(() => _remote.deactivateDeviceToken(token));

  @override
  Future<ApiResult<PaginatedNotifications>> fetchNotifications({
    int page = 1,
    int perPage = 20,
    bool unreadOnly = false,
  }) =>
      guardApiCall(
        () => _remote.fetchNotifications(
          page: page,
          perPage: perPage,
          unreadOnly: unreadOnly,
        ),
      );

  @override
  Future<ApiResult<int>> fetchUnreadCount() =>
      guardApiCall(() => _remote.fetchUnreadCount());

  @override
  Future<ApiResult<NotificationMarkReadResult>> markAsRead(
    int notificationId,
  ) =>
      guardApiCall(() => _remote.markAsRead(notificationId));

  @override
  Future<ApiResult<NotificationMarkAllReadResult>> markAllAsRead() =>
      guardApiCall(() => _remote.markAllAsRead());
}
