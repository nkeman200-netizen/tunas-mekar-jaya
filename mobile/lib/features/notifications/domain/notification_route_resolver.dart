import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

/// Memetakan item notifikasi ke rute kanonik [AppRoutes] berbasis role & sanitasi whitelist.
/// Dilarang meneruskan string `deep_link` mentah secara langsung ke GoRouter.
String? resolveNotificationTargetRoute({
  required AuthUserRole role,
  required NotificationItem item,
}) {
  final resolvedOrderId = item.orderId ?? item.data?.parsedOrderId;
  final hasValidOrder = resolvedOrderId != null && resolvedOrderId > 0;

  return switch (role) {
    AuthUserRole.customer =>
      hasValidOrder ? AppRoutes.customerOrderDetailPath(resolvedOrderId) : null,
    AuthUserRole.owner => (item.type == 'cancellation_requested' ||
            item.data?.deepLink == AppRoutes.adminOwnerCancellations)
        ? AppRoutes.adminOwnerCancellations
        : (hasValidOrder ? AppRoutes.adminOrderDetailPath(resolvedOrderId) : null),
    AuthUserRole.staff =>
      hasValidOrder ? AppRoutes.adminOrderDetailPath(resolvedOrderId) : null,
  };
}
