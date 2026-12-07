import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

class NotificationDataPayloadModel {
  const NotificationDataPayloadModel._();

  static NotificationDataPayload? fromDynamic(dynamic raw) {
    if (raw is! Map<String, dynamic> || raw.isEmpty) {
      return null;
    }

    String? str(String key) {
      final v = raw[key];
      if (v == null) {
        return null;
      }
      final s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    return NotificationDataPayload(
      orderId: str('order_id'),
      orderCode: str('order_code'),
      status: str('status'),
      deepLink: str('deep_link'),
      trackingNumber: str('tracking_number'),
    );
  }
}

class NotificationItemModel {
  const NotificationItemModel._();

  static NotificationItem fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      orderId: (json['order_id'] as num?)?.toInt(),
      type: (json['type'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      data: NotificationDataPayloadModel.fromDynamic(json['data']),
      isRead: (json['is_read'] as bool?) ?? false,
      readAt: _parseUtc(json['read_at']),
      createdAt: _parseUtc(json['created_at']),
    );
  }

  static DateTime? _parseUtc(dynamic value) {
    if (value is! String || value.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value.trim())?.toUtc();
  }
}

class PaginatedNotificationsModel {
  const PaginatedNotificationsModel._();

  static PaginatedNotifications fromJson(Map<String, dynamic> root) {
    final rawData = root['data'];
    if (rawData != null && rawData is! List<dynamic>) {
      throw const FormatException('Data notifikasi tidak valid.');
    }
    final List<dynamic> rawItems =
        rawData is List<dynamic> ? rawData : const <dynamic>[];
    final meta = root['meta'] is Map<String, dynamic>
        ? root['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedNotifications(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(NotificationItemModel.fromJson)
          .toList(growable: false),
      page: (meta['page'] as num?)?.toInt() ?? 1,
      perPage: (meta['perPage'] as num?)?.toInt() ?? 20,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
}

class DeviceTokenStatusModel {
  const DeviceTokenStatusModel._();

  static DeviceTokenStatus fromJson(Map<String, dynamic> data) {
    return DeviceTokenStatus(
      id: (data['id'] as num?)?.toInt() ?? 0,
      platform: (data['platform'] as String?) ?? 'android',
      deviceName: data['device_name'] as String?,
      isActive: (data['is_active'] as bool?) ?? false,
      lastSeenAt: NotificationItemModel._parseUtc(data['last_seen_at']),
    );
  }
}

class NotificationMarkReadResultModel {
  const NotificationMarkReadResultModel._();

  static NotificationMarkReadResult fromJson(Map<String, dynamic> data) {
    final rawNotif = data['notification'];
    if (rawNotif is! Map<String, dynamic>) {
      throw const FormatException('Payload notification mark-read tidak valid.');
    }
    return NotificationMarkReadResult(
      notification: NotificationItemModel.fromJson(rawNotif),
      unreadCount: (data['unread_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class NotificationMarkAllReadResultModel {
  const NotificationMarkAllReadResultModel._();

  static NotificationMarkAllReadResult fromJson(Map<String, dynamic> data) {
    return NotificationMarkAllReadResult(
      updatedCount: (data['updated_count'] as num?)?.toInt() ?? 0,
      unreadCount: (data['unread_count'] as num?)?.toInt() ?? 0,
    );
  }
}
