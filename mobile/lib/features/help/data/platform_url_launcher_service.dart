import 'package:flutter/services.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:url_launcher/url_launcher.dart';

class PlatformUrlLauncherService implements UrlLauncherService {
  const PlatformUrlLauncherService();

  static const Set<String> _allowedHosts = {
    'wa.me',
    'api.whatsapp.com',
  };

  static bool isAllowedWhatsappUri(Uri? uri) {
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      return false;
    }
    return _allowedHosts.contains(uri.host.toLowerCase());
  }

  @override
  Future<bool> launchExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (!isAllowedWhatsappUri(uri)) {
      return false;
    }

    try {
      return await launchUrl(
        uri!,
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
