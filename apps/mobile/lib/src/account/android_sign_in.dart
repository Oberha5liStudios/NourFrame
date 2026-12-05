import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../services/mobile_authorization.dart';

/// Displays only our first-party identity provider. Passwords are submitted
/// directly by its form; no JavaScript channel is exposed to the page.
class AndroidSignIn extends StatefulWidget {
  const AndroidSignIn({
    super.key,
    required this.transaction,
    required this.result,
  });
  static Future<void> clearCookies() async {
    await WebViewCookieManager().clearCookies();
  }

  final MobileAuthorization transaction;
  final Completer<String?> result;
  @override
  State<AndroidSignIn> createState() => _AndroidSignInState();
}

class _AndroidSignInState extends State<AndroidSignIn>
    with WidgetsBindingObserver {
  WebViewController? controller;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!widget.result.isCompleted) widget.result.complete(null);
    super.dispose();
  }

  void cancel() {
    if (!widget.result.isCompleted) widget.result.complete(null);
  }

  @override
  Future<bool> didPopRoute() async {
    cancel();
    return true;
  }

  Future<void> open() async {
    try {
      final view = WebViewController();
      await view.setJavaScriptMode(JavaScriptMode.disabled);
      final android = view.platform as AndroidWebViewController;
      await android.setAllowFileAccess(false);
      await android.setAllowContentAccess(false);
      await android.setMixedContentMode(MixedContentMode.neverAllow);
      final cookies = WebViewCookieManager();
      await cookies.clearCookies();
      await (cookies.platform as AndroidWebViewCookieManager)
          .setAcceptThirdPartyCookies(android, false);
      await view.setBackgroundColor(Colors.white);
      await view.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null &&
                request.isMainFrame &&
                widget.transaction.isCallback(uri)) {
              if (!widget.result.isCompleted) {
                try {
                  widget.result.complete(widget.transaction.codeFrom(uri));
                } on FormatException {
                  widget.result.completeError(
                    const FormatException('Invalid sign-in response.'),
                  );
                }
              }
              return NavigationDecision.prevent;
            }
            if (uri != null && widget.transaction.isRealmPage(uri)) {
              return NavigationDecision.navigate;
            }
            if (mounted && request.isMainFrame) {
              setState(
                () => error =
                    'This link is outside your NourFrame sign-in service.',
              );
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => loading = false);
          },
          onWebResourceError: (failure) {
            if (mounted &&
                failure.isForMainFrame == true &&
                !widget.result.isCompleted) {
              setState(
                () => error = 'Could not load sign-in. Check your connection and try again.',
              );
            }
          },
        ),
      );
      if (!mounted) return;
      setState(() => controller = view);
      await view.loadRequest(widget.transaction.start);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not open secure sign-in on this phone.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      title: const Text('Sign in'),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: cancel,
      ),
    ),
    body: error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(error!),
            ),
          )
        : Column(
            children: [
              if (loading) const LinearProgressIndicator(),
              if (controller != null)
                Expanded(child: WebViewWidget(controller: controller!)),
            ],
          ),
  );
}
