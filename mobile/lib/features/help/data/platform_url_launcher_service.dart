import 'package:flutter/services.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:url_launcher/url_launcher.dart';

class PlatformUrlLauncherService implements UrlLauncherService {
  const PlatformUrlLauncherService();

  static const Set<String> _allowedHosts = {
    'wa.me',
    'api.whatsapp.com',
  };

  static const Set<String> _allowedPaymentSchemes = {
    'gojek',
    'shopeeid',
    'dana',
    'ovo',
    'linkaja',
  };

  static bool isAllowedWhatsappUri(Uri? uri) {
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      return false;
    }
    return _allowedHosts.contains(uri.host.toLowerCase());
  }

  static bool isAllowedPaymentDeepLinkUri(Uri? uri) {
    if (uri == null) return false;
    return _allowedPaymentSchemes.contains(uri.scheme.toLowerCase());
  }

  @override
  Future<bool> launchExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (!isAllowedWhatsappUri(uri)) {
      return false;
    }
    return _launchUri(uri!);
  }

  @override
  Future<bool> launchPaymentDeepLink(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (!isAllowedPaymentDeepLinkUri(uri)) {
      return false;
    }
    return _launchUri(uri!);
  }

  Future<bool> _launchUri(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
