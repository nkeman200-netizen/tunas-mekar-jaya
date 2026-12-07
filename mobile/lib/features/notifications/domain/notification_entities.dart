import 'package:equatable/equatable.dart';

enum NotificationInboxTab {
  all,
  unread;

  bool get unreadOnly => this == NotificationInboxTab.unread;

  String get label => switch (this) {
        NotificationInboxTab.all => 'Semua',
        NotificationInboxTab.unread => 'Belum Dibaca',
      };
}

class NotificationDataPayload extends Equatable {
  const NotificationDataPayload({
    this.orderId,
    this.orderCode,
    this.status,
    this.deepLink,
    this.trackingNumber,
  });

  final String? orderId;
  final String? orderCode;
  final String? status;
  final String? deepLink;
  final String? trackingNumber;

  int? get parsedOrderId =>
      orderId == null ? null : int.tryParse(orderId!.trim());

  @override
  List<Object?> get props => [
        orderId,
        orderCode,
        status,
        deepLink,
        trackingNumber,
      ];
}

class NotificationItem extends Equatable {
  const NotificationItem({
    required this.id,
    required this.orderId,
    required this.type,
    required this.title,
    required this.body,
    required this.data,
    required this.isRead,
    required this.readAt,
    required this.createdAt,
  });

  final int id;
  final int? orderId;
  final String type;
  final String title;
  final String body;
  final NotificationDataPayload? data;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? createdAt;

  NotificationItem copyWith({
    bool? isRead,
    DateTime? readAt,
  }) {
    return NotificationItem(
      id: id,
      orderId: orderId,
      type: type,
      title: title,
      body: body,
      data: data,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        orderId,
        type,
        title,
        body,
        data,
        isRead,
        readAt,
        createdAt,
      ];
}

class PaginatedNotifications extends Equatable {
  const PaginatedNotifications({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<NotificationItem> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => totalPages > 0 && page < totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}

class DeviceTokenStatus extends Equatable {
  const DeviceTokenStatus({
    required this.id,
    required this.platform,
    required this.deviceName,
    required this.isActive,
    required this.lastSeenAt,
  });

  final int id;
  final String platform;
  final String? deviceName;
  final bool isActive;
  final DateTime? lastSeenAt;

  @override
  List<Object?> get props => [id, platform, deviceName, isActive, lastSeenAt];
}

class NotificationMarkReadResult extends Equatable {
  const NotificationMarkReadResult({
    required this.notification,
    required this.unreadCount,
  });

  final NotificationItem notification;
  final int unreadCount;

  @override
  List<Object?> get props => [notification, unreadCount];
}

class NotificationMarkAllReadResult extends Equatable {
  const NotificationMarkAllReadResult({
    required this.updatedCount,
    required this.unreadCount,
  });

  final int updatedCount;
  final int unreadCount;

  @override
  List<Object?> get props => [updatedCount, unreadCount];
}
