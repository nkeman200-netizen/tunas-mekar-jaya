import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';

/// DTO `TokenPairData` sinkron 100% terhadap `docs/api/openapi.json`.
class AuthTokensModel extends AuthTokens {
  const AuthTokensModel({
    required super.accessToken,
    required super.refreshToken,
    required super.tokenType,
    required super.expiresIn,
  });

  factory AuthTokensModel.fromJson(Map<String, dynamic> json) {
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final tokenType = json['token_type'];
    final expiresIn = json['expires_in'];

    if (accessToken is! String ||
        accessToken.trim().isEmpty ||
        refreshToken is! String ||
        refreshToken.trim().isEmpty ||
        tokenType is! String ||
        tokenType.trim().isEmpty ||
        expiresIn is! int ||
        expiresIn <= 0) {
      throw const FormatException('Payload TokenPairData tidak sesuai skema OpenAPI.');
    }

    return AuthTokensModel(
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: tokenType,
      expiresIn: expiresIn,
    );
  }
}
