import 'dart:async';

import 'package:flutter/foundation.dart';

/// Adaptor reaktif Stream BLoC/Cubit ke `Listenable` untuk `GoRouter.refreshListenable`.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    final source = stream.isBroadcast ? stream : stream.asBroadcastStream();
    _subscription = source.listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
