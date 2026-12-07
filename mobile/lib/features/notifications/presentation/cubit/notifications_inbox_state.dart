import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';

class NotificationsInboxState extends Equatable {
  const NotificationsInboxState({
    this.tab = NotificationInboxTab.all,
    this.items = const [],
    this.page = 1,
    this.totalPages = 0,
    this.total = 0,
    this.unreadCount = 0,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.isMarkingAll = false,
    this.markingIds = const {},
    this.failure,
    this.actionFailure,
    this.hasInitialized = false,
  });

  final NotificationInboxTab tab;
  final List<NotificationItem> items;
  final int page;
  final int totalPages;
  final int total;
  final int unreadCount;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isRefreshing;
  final bool isMarkingAll;
  final Set<int> markingIds;
  final AppFailure? failure;
  final AppFailure? actionFailure;
  final bool hasInitialized;

  bool get hasMore => totalPages > 0 && page < totalPages;

  NotificationsInboxState copyWith({
    NotificationInboxTab? tab,
    List<NotificationItem>? items,
    int? page,
    int? totalPages,
    int? total,
    int? unreadCount,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isRefreshing,
    bool? isMarkingAll,
    Set<int>? markingIds,
    AppFailure? Function()? failure,
    AppFailure? Function()? actionFailure,
    bool? hasInitialized,
  }) {
    return NotificationsInboxState(
      tab: tab ?? this.tab,
      items: items ?? this.items,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      total: total ?? this.total,
      unreadCount: unreadCount ?? this.unreadCount,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isMarkingAll: isMarkingAll ?? this.isMarkingAll,
      markingIds: markingIds ?? this.markingIds,
      failure: failure != null ? failure() : this.failure,
      actionFailure:
          actionFailure != null ? actionFailure() : this.actionFailure,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }

  @override
  List<Object?> get props => [
        tab,
        items,
        page,
        totalPages,
        total,
        unreadCount,
        isLoading,
        isLoadingMore,
        isRefreshing,
        isMarkingAll,
        markingIds,
        failure,
        actionFailure,
        hasInitialized,
      ];
}
