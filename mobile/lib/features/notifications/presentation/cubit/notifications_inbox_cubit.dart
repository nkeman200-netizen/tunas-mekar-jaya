import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notification_entities.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/notifications_inbox_state.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_cubit.dart';

class NotificationsInboxCubit extends Cubit<NotificationsInboxState> {
  NotificationsInboxCubit(
    this._repository, {
    UnreadNotificationsCubit? unreadCubit,
    int? initialUnreadCount,
  })  : _unreadCubit = unreadCubit,
        super(
          NotificationsInboxState(
            unreadCount: initialUnreadCount ??
                unreadCubit?.state.unreadCount ??
                0,
          ),
        );

  final NotificationsRepository _repository;
  final UnreadNotificationsCubit? _unreadCubit;

  static const int _perPage = 20;
  int _loadSeq = 0;

  Future<void> loadNotifications({bool showLoading = true}) async {
    final targetTab = state.tab;
    final reqSeq = ++_loadSeq;

    if (!isClosed) {
      emit(
        state.copyWith(
          isLoading: showLoading,
          isRefreshing: !showLoading,
          isLoadingMore: false,
          failure: () => null,
          actionFailure: () => null,
        ),
      );
    }

    final result = await _repository.fetchNotifications(
      page: 1,
      perPage: _perPage,
      unreadOnly: targetTab.unreadOnly,
    );
    if (isClosed || reqSeq != _loadSeq || state.tab != targetTab) {
      return;
    }

    switch (result) {
      case ApiSuccess<PaginatedNotifications>(:final data):
        var resolvedUnread = state.unreadCount;
        if (!targetTab.unreadOnly) {
          final unreadInPage = data.items.where((e) => !e.isRead).length;
          if (data.totalPages <= 1) {
            resolvedUnread = data.total == 0 ? 0 : unreadInPage;
            _unreadCubit?.applyUnreadCount(resolvedUnread);
          } else if (unreadInPage > resolvedUnread) {
            resolvedUnread = unreadInPage;
            _unreadCubit?.applyUnreadCount(resolvedUnread);
          }
        } else {
          resolvedUnread = data.total;
          _unreadCubit?.applyUnreadCount(data.total);
        }

        emit(
          state.copyWith(
            items: data.items,
            page: data.page,
            totalPages: data.totalPages,
            total: data.total,
            unreadCount: resolvedUnread,
            isLoading: false,
            isRefreshing: false,
            hasInitialized: true,
            failure: () => null,
          ),
        );
      case ApiError<PaginatedNotifications>(:final failure):
        emit(
          state.copyWith(
            isLoading: false,
            isRefreshing: false,
            hasInitialized: true,
            failure: state.items.isEmpty ? () => failure : null,
            actionFailure: state.items.isNotEmpty ? () => failure : null,
          ),
        );
    }
  }

  Future<void> refresh() => loadNotifications(showLoading: false);

  Future<void> switchTab(NotificationInboxTab tab) async {
    if (state.tab == tab && state.hasInitialized) {
      return;
    }
    emit(
      state.copyWith(
        tab: tab,
        items: const [],
        page: 1,
        totalPages: 0,
        total: 0,
        hasInitialized: false,
        failure: () => null,
        actionFailure: () => null,
      ),
    );
    await loadNotifications();
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }

    final targetTab = state.tab;
    final reqSeq = _loadSeq;
    final nextPage = state.page + 1;

    emit(state.copyWith(isLoadingMore: true, actionFailure: () => null));

    final result = await _repository.fetchNotifications(
      page: nextPage,
      perPage: _perPage,
      unreadOnly: targetTab.unreadOnly,
    );
    if (isClosed || reqSeq != _loadSeq || state.tab != targetTab) {
      return;
    }

    switch (result) {
      case ApiSuccess<PaginatedNotifications>(:final data):
        final existingIds = state.items.map((e) => e.id).toSet();
        final merged = [
          ...state.items,
          ...data.items.where((e) => !existingIds.contains(e.id)),
        ];
        emit(
          state.copyWith(
            items: merged,
            page: data.page,
            totalPages: data.totalPages,
            total: data.total,
            isLoadingMore: false,
          ),
        );
      case ApiError<PaginatedNotifications>(:final failure):
        emit(
          state.copyWith(
            isLoadingMore: false,
            actionFailure: () => failure,
          ),
        );
    }
  }

  Future<bool> markAsRead(int notificationId) async {
    if (state.markingIds.contains(notificationId)) {
      return false;
    }

    final originTab = state.tab;
    final originSeq = _loadSeq;

    emit(
      state.copyWith(
        markingIds: {...state.markingIds, notificationId},
        actionFailure: () => null,
      ),
    );

    final result = await _repository.markAsRead(notificationId);
    if (isClosed) {
      return false;
    }

    final nextMarking = Set<int>.from(state.markingIds)..remove(notificationId);

    switch (result) {
      case ApiSuccess<NotificationMarkReadResult>(:final data):
        _unreadCubit?.applyUnreadCount(data.unreadCount);
        if (originSeq != _loadSeq || state.tab != originTab) {
          emit(
            state.copyWith(
              markingIds: nextMarking,
              unreadCount: data.unreadCount,
            ),
          );
          return true;
        }

        // Pada tab Belum Dibaca maupun Semua, pertahankan item di list dengan status isRead = true (anti offset bug F4)
        final updatedItems = state.items
            .map(
              (item) => item.id == notificationId ? data.notification : item,
            )
            .toList(growable: false);

        emit(
          state.copyWith(
            items: updatedItems,
            unreadCount: data.unreadCount,
            markingIds: nextMarking,
          ),
        );
        return true;
      case ApiError<NotificationMarkReadResult>(:final failure):
        emit(
          state.copyWith(
            markingIds: nextMarking,
            actionFailure: () => failure,
          ),
        );
        return false;
    }
  }

  Future<bool> markAllRead() async {
    if (state.isMarkingAll || state.unreadCount <= 0) {
      return false;
    }

    final originTab = state.tab;
    final originSeq = _loadSeq;

    emit(state.copyWith(isMarkingAll: true, actionFailure: () => null));

    final result = await _repository.markAllAsRead();
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess<NotificationMarkAllReadResult>(:final data):
        _unreadCubit?.applyUnreadCount(data.unreadCount);
        if (originSeq != _loadSeq || state.tab != originTab) {
          emit(
            state.copyWith(
              isMarkingAll: false,
              unreadCount: data.unreadCount,
            ),
          );
          return true;
        }

        final updatedItems = state.items
            .map(
              (item) => item.isRead
                  ? item
                  : item.copyWith(
                      isRead: true,
                      readAt: DateTime.now().toUtc(),
                    ),
            )
            .toList(growable: false);

        emit(
          state.copyWith(
            items: updatedItems,
            unreadCount: data.unreadCount,
            isMarkingAll: false,
          ),
        );
        return true;
      case ApiError<NotificationMarkAllReadResult>(:final failure):
        emit(
          state.copyWith(
            isMarkingAll: false,
            actionFailure: () => failure,
          ),
        );
        return false;
    }
  }

  void clearActionFailure() {
    if (!isClosed && state.actionFailure != null) {
      emit(state.copyWith(actionFailure: () => null));
    }
  }
}
