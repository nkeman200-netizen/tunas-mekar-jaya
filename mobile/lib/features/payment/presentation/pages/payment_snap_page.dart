import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:webview_flutter/webview_flutter.dart';

enum SnapNavigationAction {
  finishCallback,
  externalAppDeepLink,
  intentScheme,
  allowInWebView,
  blockUnsafe,
}

typedef SnapWebViewWidgetBuilder = Widget Function(
  BuildContext context,
  Uri snapUri,
  VoidCallback onCallbackDetected,
);

class PaymentSnapPage extends StatefulWidget {
  const PaymentSnapPage({
    required this.snapUrl,
    this.urlLauncherService,
    this.webViewBuilder,
    super.key,
  });

  final String snapUrl;
  final UrlLauncherService? urlLauncherService;
  final SnapWebViewWidgetBuilder? webViewBuilder;

  static const Set<String> _externalAppSchemes = {
    'gojek',
    'shopeeid',
    'dana',
    'ovo',
    'linkaja',
  };

  /// Validasi pre-load: URL awal Snap wajib HTTPS pada host Midtrans resmi.
  static bool isAllowedInitialSnapUri(Uri? uri) {
    if (uri == null) return false;
    if (uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'midtrans.com' || host.endsWith('.midtrans.com');
  }

  /// Klasifikasi aturan navigasi dalam sesi Snap (mendukung 3DS bank, callback finish, & e-wallet deep-link).
  static SnapNavigationAction classifyNavigationUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return SnapNavigationAction.blockUnsafe;

    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'about' && rawUrl.trim().toLowerCase() == 'about:blank') {
      return SnapNavigationAction.allowInWebView;
    }

    if (_externalAppSchemes.contains(scheme)) {
      return SnapNavigationAction.externalAppDeepLink;
    }

    if (scheme == 'intent') {
      return SnapNavigationAction.intentScheme;
    }

    if (scheme != 'https') {
      return SnapNavigationAction.blockUnsafe;
    }

    final host = uri.host.toLowerCase();
    final isMidtransHost =
        host == 'midtrans.com' || host.endsWith('.midtrans.com');

    if (!isMidtransHost) {
      final hasOrderId = uri.queryParameters.containsKey('order_id');
      final hasGatewayStatus = uri.queryParameters.containsKey('status_code') ||
          uri.queryParameters.containsKey('transaction_status');
      final path = uri.path.toLowerCase();
      final isCallbackPath = path.endsWith('/finish') ||
          path.endsWith('/unfinish') ||
          path.endsWith('/error');

      if ((hasOrderId && hasGatewayStatus) || isCallbackPath) {
        return SnapNavigationAction.finishCallback;
      }
    }

    return SnapNavigationAction.allowInWebView;
  }

  static Uri? extractIntentFallbackUrl(String intentUrl) {
    final match = RegExp(r'S\.browser_fallback_url=([^;]+)').firstMatch(intentUrl);
    if (match == null) return null;
    final String decoded;
    try {
      decoded = Uri.decodeComponent(match.group(1) ?? '');
    } catch (_) {
      return null;
    }
    final uri = Uri.tryParse(decoded.trim());
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.trim().isEmpty) {
      return null;
    }
    return uri;
  }

  @override
  State<PaymentSnapPage> createState() => _PaymentSnapPageState();
}

class _PaymentSnapPageState extends State<PaymentSnapPage> {
  WebViewController? _controller;
  double _progress = 0;
  bool _popped = false;
  late final Uri? _initialUri;
  late final bool _isValidUri;

  @override
  void initState() {
    super.initState();
    _initialUri = Uri.tryParse(widget.snapUrl.trim());
    _isValidUri = PaymentSnapPage.isAllowedInitialSnapUri(_initialUri);

    if (_isValidUri && widget.webViewBuilder == null) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (progress) {
              if (!mounted) return;
              setState(() => _progress = progress / 100.0);
            },
            onNavigationRequest: (request) => _handleNavigationRequest(request.url),
          ),
        )
        ..loadRequest(_initialUri!);
    }
  }

  NavigationDecision _handleNavigationRequest(String url) {
    final action = PaymentSnapPage.classifyNavigationUrl(url);
    switch (action) {
      case SnapNavigationAction.finishCallback:
        _closeWithSync();
        return NavigationDecision.prevent;
      case SnapNavigationAction.externalAppDeepLink:
        _launchExternalUrl(url);
        return NavigationDecision.prevent;
      case SnapNavigationAction.intentScheme:
        final fallback = PaymentSnapPage.extractIntentFallbackUrl(url);
        if (fallback != null) {
          final fallbackAction =
              PaymentSnapPage.classifyNavigationUrl(fallback.toString());
          if (fallbackAction == SnapNavigationAction.finishCallback) {
            _closeWithSync();
          } else if (fallbackAction == SnapNavigationAction.allowInWebView) {
            _controller?.loadRequest(fallback);
          }
        }
        return NavigationDecision.prevent;
      case SnapNavigationAction.allowInWebView:
        return NavigationDecision.navigate;
      case SnapNavigationAction.blockUnsafe:
        return NavigationDecision.prevent;
    }
  }

  Future<void> _launchExternalUrl(String rawUrl) async {
    final launcher = widget.urlLauncherService;
    if (launcher == null) return;
    final opened = await launcher.launchPaymentDeepLink(rawUrl);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aplikasi dompet digital belum terpasang pada perangkat ini.',
          ),
        ),
      );
    }
  }

  void _closeWithSync() {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _closeWithSync();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const Key('payment_snap_close_btn'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.close),
            tooltip: 'Tutup & periksa status',
            onPressed: _closeWithSync,
          ),
          title: const Text('Pembayaran Midtrans Snap'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress > 0 && _progress < 1
                ? LinearProgressIndicator(
                    value: _progress,
                    color: AppColors.brandPrimary,
                    backgroundColor: AppColors.borderSubtle,
                  )
                : const Divider(height: 1, color: AppColors.borderSubtle),
          ),
        ),
        body: !_isValidUri
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.screenMargin),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.gpp_bad_outlined,
                        size: 48,
                        color: AppColors.stateDanger,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Tautan Pembayaran Tidak Valid',
                        style: AppTypography.cardTitle,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Halaman pembayaran harus berasal dari domain resmi Midtrans Snap HTTPS.',
                        style: AppTypography.body.copyWith(
                          color: AppColors.inkSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton(
                        onPressed: _closeWithSync,
                        child: const Text('Kembali'),
                      ),
                    ],
                  ),
                ),
              )
            : widget.webViewBuilder != null
                ? widget.webViewBuilder!(context, _initialUri!, _closeWithSync)
                : WebViewWidget(controller: _controller!),
      ),
    );
  }
}
