import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// Hasil gabungan profil pengguna & pasangan token dari login/register/refresh.
class AuthSessionResult extends Equatable {
  const AuthSessionResult({
    required this.user,
    required this.tokens,
  });

  final AuthUser user;
  final AuthTokens tokens;

  @override
  List<Object?> get props => [user, tokens];
}
