import 'package:equatable/equatable.dart';

/// Pasangan Access & Refresh token dengan redaksi `toString()` anti bocor log.
class AuthTokens extends Equatable {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  @override
  String toString() => 'AuthTokens(redacted)';

  @override
  List<Object?> get props => [accessToken, refreshToken, tokenType, expiresIn];
}
