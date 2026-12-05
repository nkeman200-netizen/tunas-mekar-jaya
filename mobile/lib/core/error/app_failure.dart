import 'package:equatable/equatable.dart';

/// Hirarki kegagalan terstruktur yang dipetakan dari Dio / ErrorResponse CI4.
sealed class AppFailure extends Equatable {
  const AppFailure({
    required this.message,
    this.code,
    this.statusCode,
  });

  final String message;
  final String? code;
  final int? statusCode;

  @override
  List<Object?> get props => [message, code, statusCode];
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    required super.message,
    super.code = 'NETWORK_ERROR',
  });
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.message,
    required this.fieldErrors,
    super.code = 'VALIDATION_ERROR',
    super.statusCode = 422,
  });

  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => [message, code, statusCode, fieldErrors];
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure({
    required super.message,
    super.code = 'RATE_LIMIT_EXCEEDED',
    super.statusCode = 429,
  });
}

final class AuthFailure extends AppFailure {
  const AuthFailure({
    required super.message,
    super.code = 'UNAUTHORIZED',
    super.statusCode = 401,
  });
}

final class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure({
    required super.message,
    super.code = 'FORBIDDEN',
    super.statusCode = 403,
  });
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    required super.message,
    super.code,
    super.statusCode,
  });
}
