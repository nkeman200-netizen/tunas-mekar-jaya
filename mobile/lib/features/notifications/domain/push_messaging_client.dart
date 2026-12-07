import 'package:equatable/equatable.dart';

/// Pesan push FCM terstandarisasi untuk foreground banner & deep-link tap handler.
class IncomingPushMessage extends Equatable {
  const IncomingPushMessage({
    this.title,
    this.body,
    this.data = const <String, dynamic>{},
  });

  final String? title;
  final String? body;
  final Map<String, dynamic> data;

  String get displayText {
    final t = title?.trim() ?? '';
    final b = body?.trim() ?? '';
    if (t.isNotEmpty && b.isNotEmpty) {
      return '$t — $b';
    }
    if (t.isNotEmpty) {
      return t;
    }
    return b;
  }

  @override
  List<Object?> get props => [title, body, data];
}

/// Abstraksi tipis di atas FirebaseMessaging agar 100% mudah diuji tanpa native channel.
abstract class PushMessagingClient {
  Future<bool> requestPermission();

  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  Stream<IncomingPushMessage> get onForegroundMessage;

  Stream<IncomingPushMessage> get onMessageOpenedApp;

  Future<IncomingPushMessage?> getInitialMessage();
}
