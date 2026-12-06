abstract interface class UrlLauncherService {
  Future<bool> launchExternalUrl(String rawUrl);

  Future<bool> launchPaymentDeepLink(String rawUrl);
}
