import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// 3 State ramping AuthSessionCubit (Opsi B — tanpa layar penahan offline).
sealed class AuthSessionState extends Equatable {
  const AuthSessionState();

  @override
  List<Object?> get props => [];
}

final class AuthSessionBootstrapping extends AuthSessionState {
  const AuthSessionBootstrapping();
}

final class AuthSessionAuthenticated extends AuthSessionState {
  const AuthSessionAuthenticated(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthSessionGuest extends AuthSessionState {
  const AuthSessionGuest({
    this.notice,
    this.isOffline = false,
    this.isRetryingOffline = false,
  });

  final String? notice;
  final bool isOffline;
  final bool isRetryingOffline;

  @override
  List<Object?> get props => [notice, isOffline, isRetryingOffline];
}
