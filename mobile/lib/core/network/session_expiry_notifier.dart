import 'dart:async';

import 'package:equatable/equatable.dart';

/// Event pemberitahuan bahwa sesi token dicabut/kedaluwarsa secara terminal.
final class SessionExpiredEvent extends Equatable {
  const SessionExpiredEvent({
    required this.code,
    required this.message,
  });

  final String code;
  final String message;

  @override
  List<Object?> get props => [code, message];
}

/// Pemutus siklus DI antara DioClient <-> AuthInterceptor <-> AuthSessionCubit.
class SessionExpiryNotifier {
  final StreamController<SessionExpiredEvent> _controller =
      StreamController<SessionExpiredEvent>.broadcast();

  Stream<SessionExpiredEvent> get stream => _controller.stream;

  void notify(String code, String message) {
    if (!_controller.isClosed) {
      _controller.add(SessionExpiredEvent(code: code, message: message));
    }
  }

  Future<void> dispose() async {
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}
