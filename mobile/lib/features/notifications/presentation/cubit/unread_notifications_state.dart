import 'package:equatable/equatable.dart';

class UnreadNotificationsState extends Equatable {
  const UnreadNotificationsState({
    this.unreadCount = 0,
    this.userId,
    this.isLoading = false,
  });

  final int unreadCount;
  final int? userId;
  final bool isLoading;

  UnreadNotificationsState copyWith({
    int? unreadCount,
    int? Function()? userId,
    bool? isLoading,
  }) {
    return UnreadNotificationsState(
      unreadCount: unreadCount ?? this.unreadCount,
      userId: userId != null ? userId() : this.userId,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => [unreadCount, userId, isLoading];
}
