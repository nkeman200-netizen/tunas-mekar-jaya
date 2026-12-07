import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/notifications/domain/notifications_repository.dart';
import 'package:tunas_mekar_jaya/features/notifications/presentation/cubit/unread_notifications_state.dart';

class UnreadNotificationsCubit extends Cubit<UnreadNotificationsState> {
  UnreadNotificationsCubit(
    this._repository, {
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        super(const UnreadNotificationsState());

  final NotificationsRepository _repository;
  final DateTime Function() _clock;

  static const Duration resumeCooldown = Duration(seconds: 15);

  int _seq = 0;
  DateTime? _lastFetchedAt;

  Future<void> loadUnreadCount({required int userId}) async {
    if (userId <= 0) {
      return;
    }

    final isNewUser = state.userId != null && state.userId != userId;
    final reqSeq = ++_seq;

    if (!isClosed) {
      emit(
        state.copyWith(
          unreadCount: isNewUser ? 0 : state.unreadCount,
          userId: () => userId,
          isLoading: true,
        ),
      );
    }

    final result = await _repository.fetchUnreadCount();
    if (isClosed || reqSeq != _seq) {
      return;
    }

    if (result is ApiSuccess<int>) {
      _lastFetchedAt = _clock();
      emit(
        UnreadNotificationsState(
          unreadCount: result.data < 0 ? 0 : result.data,
          userId: userId,
          isLoading: false,
        ),
      );
    } else {
      emit(state.copyWith(isLoading: false));
    }
  }

  Future<void> refreshIfDue({required int userId}) async {
    if (userId <= 0 || state.isLoading) {
      return;
    }
    final last = _lastFetchedAt;
    if (last != null &&
        state.userId == userId &&
        _clock().difference(last) < resumeCooldown) {
      return;
    }
    await loadUnreadCount(userId: userId);
  }

  void applyUnreadCount(int count, {int? userId}) {
    _seq++;
    _lastFetchedAt = _clock();
    final safeCount = count < 0 ? 0 : count;
    if (!isClosed) {
      emit(
        UnreadNotificationsState(
          unreadCount: safeCount,
          userId: userId ?? state.userId,
          isLoading: false,
        ),
      );
    }
  }

  void reset() {
    _seq++;
    _lastFetchedAt = null;
    if (!isClosed) {
      emit(const UnreadNotificationsState());
    }
  }
}
