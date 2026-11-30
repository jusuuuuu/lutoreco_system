import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'api_client.dart';

class AndroidCaptchaCheckbox extends StatefulWidget {
  final int resetVersion;
  final ValueChanged<String?> onToken;

  const AndroidCaptchaCheckbox({
    super.key,
    required this.resetVersion,
    required this.onToken,
  });

  @override
  State<AndroidCaptchaCheckbox> createState() => _AndroidCaptchaCheckboxState();
}

class _AndroidCaptchaCheckboxState extends State<AndroidCaptchaCheckbox> {
  static const double _normalHeight = 132;
  static const double _challengeHeight = 540;

  WebViewController? _controller;

  bool _verified = false;
  bool _loading = true;

  double _height = _normalHeight;

  String? _error;

  Timer? _expiryTimer;
  Timer? _loadingTimer;

  int _generation = 0;

  bool _isCurrent(int generation) {
    return mounted && generation == _generation;
  }

  @override
  void initState() {
    super.initState();
    _scheduleLoad();
  }

  void _scheduleLoad() {
    final generation = _generation;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isCurrent(generation)) {
        unawaited(_loadVerification());
      }
    });
  }

  void _invalidate() {
    _generation++;

    _expiryTimer?.cancel();
    _loadingTimer?.cancel();

    _controller = null;
    _verified = false;
    _loading = true;
    _height = _normalHeight;
    _error = null;
  }

  @override
  void didUpdateWidget(covariant AndroidCaptchaCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.resetVersion != widget.resetVersion) {
      _invalidate();
      _scheduleLoad();
    }
  }

  @override
  void dispose() {
    _invalidate();
    super.dispose();
  }

  void _completeVerification(String token, int generation) {
    if (!_isCurrent(generation) || _verified) return;

    if (token.isEmpty || token.length > 4096) return;

    _loadingTimer?.cancel();
    _expiryTimer?.cancel();

    setState(() {
      _verified = true;
      _loading = false;
      _height = _normalHeight;
      _error = null;
    });

    // Keep the genuine Google checkbox visible.
    widget.onToken(token);

    // Refresh locally before Google's token expires.
    _expiryTimer = Timer(const Duration(seconds: 90), () {
      if (_isCurrent(generation)) {
        unawaited(_loadVerification());
      }
    });
  }

  void _showError(String message, int generation) {
    if (!_isCurrent(generation)) return;

    setState(() {
      _invalidate();
      _loading = false;
      _error = message;
    });

    widget.onToken(null);
  }

  void _updateLayout(String state, int generation) {
    if (!_isCurrent(generation)) return;

    if (state != 'ready' && state != 'challenge') {
      return;
    }

    _loadingTimer?.cancel();

    final height = state == 'challenge' && !_verified
        ? _challengeHeight
        : _normalHeight;

    if (_height == height && !_loading) return;

    setState(() {
      _height = height;
      _loading = false;
      _error = null;
    });
  }

  Future<void> _loadVerification() async {
    if (!mounted) return;

    setState(_invalidate);

    final generation = _generation;

    widget.onToken(null);

    _loadingTimer = Timer(const Duration(seconds: 90), () {
      _showError(
        'Verification is taking too long. '
        'Check your connection and try again.',
        generation,
      );
    });

    try {
      final base = ApiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');

      final uri = Uri.parse('$base/api/auth/mobile-captcha');

      final isLocalDebug =
          kDebugMode && uri.scheme == 'http' && uri.host == 'localhost';

      if (uri.scheme != 'https' && !isLocalDebug) {
        throw StateError('Security verification requires HTTPS.');
      }

      final controller = WebViewController();

      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);

      await controller.setBackgroundColor(Colors.white);

      await controller.addJavaScriptChannel(
        'LutoCaptcha',
        onMessageReceived: (message) {
          _completeVerification(message.message.trim(), generation);
        },
      );

      await controller.addJavaScriptChannel(
        'LutoCaptchaLayout',
        onMessageReceived: (message) {
          _updateLayout(message.message, generation);
        },
      );

      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) async {
            if (!_isCurrent(generation)) return;

            try {
              await controller.runJavaScript(r'''
                (function () {
                  if (window.__lutoCaptchaInline) return;
                  window.__lutoCaptchaInline = true;

                  // Style only LutoReco's surrounding page.
                  // Do not modify Google's CAPTCHA contents.
                  const style =
                    document.createElement('style');

                  style.textContent = `
                    body {
                      margin: 0;
                      padding: 4px 0;
                      background: #ffffff;
                    }

                    .container {
                      width: 100%;
                      max-width: 420px;
                      margin: 0 auto;
                    }

                    .container > .brand,
                    .container > h2,
                    .container > p {
                      display: none;
                    }

                    .captcha-wrapper {
                      margin: 4px auto;
                    }

                    #status {
                      margin: 6px 4px;
                      font-size: 11px;
                      line-height: 1.3;
                    }
                  `;

                  document.head.appendChild(style);

                  function visible(frame) {
                    if (!frame) return false;

                    for (
                      let node = frame;
                      node;
                      node = node.parentElement
                    ) {
                      const css =
                        window.getComputedStyle(node);

                      if (
                        css.display === 'none' ||
                        css.visibility === 'hidden' ||
                        Number(css.opacity) === 0
                      ) {
                        return false;
                      }
                    }

                    const rect =
                      frame.getBoundingClientRect();

                    return (
                      rect.width > 0 &&
                      rect.height > 0 &&
                      rect.right > 0 &&
                      rect.left < window.innerWidth &&
                      rect.bottom > 0
                    );
                  }

                  let previousState = '';

                  function reportLayout() {
                    const frames = Array.from(
                      document.querySelectorAll('iframe')
                    );

                    const challenge = frames.some(
                      frame =>
                        (frame.src || '').includes(
                          '/bframe'
                        ) && visible(frame)
                    );

                    const checkbox = frames.some(
                      frame =>
                        (frame.src || '').includes(
                          '/anchor'
                        ) && visible(frame)
                    );

                    const state = challenge
                      ? 'challenge'
                      : checkbox
                        ? 'ready'
                        : 'waiting';

                    if (
                      state !== previousState &&
                      window.LutoCaptchaLayout
                    ) {
                      previousState = state;

                      window.LutoCaptchaLayout
                        .postMessage(state);
                    }
                  }

                  reportLayout();

                  window.setInterval(
                    reportLayout,
                    200
                  );
                })();
              ''');
            } catch (_) {
              // Preserve challenge usability if
              // automatic layout observation fails.
              if (!_isCurrent(generation)) return;

              _loadingTimer?.cancel();

              setState(() {
                _loading = false;
                _height = _challengeHeight;
              });
            }
          },

          onWebResourceError: (error) {
            if (error.isForMainFrame != true) return;

            _showError(
              'Could not load security verification. '
              'Check your connection and try again.',
              generation,
            );
          },

          onNavigationRequest: (request) {
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }

            final target = Uri.tryParse(request.url);

            if (target != null &&
                target.scheme == uri.scheme &&
                target.host == uri.host &&
                target.port == uri.port &&
                target.path == uri.path &&
                target.userInfo.isEmpty) {
              return NavigationDecision.navigate;
            }

            return NavigationDecision.prevent;
          },
        ),
      );

      if (!_isCurrent(generation)) return;

      setState(() {
        _controller = controller;
      });

      await controller.loadRequest(uri);
    } catch (_) {
      _showError(
        'Unable to start CAPTCHA verification. '
        'Check your connection and try again.',
        generation,
      );
    }
  }

  Widget _errorView() {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.wifi_off_rounded, color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colors.onSurface),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _loadVerification,
            child: const Text('Retry CAPTCHA'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (_error != null) {
      return _errorView();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: LinearProgressIndicator(minHeight: 2),
          ),

        if (controller == null)
          const SizedBox(
            height: 85,
            child: Center(child: Text('Loading CAPTCHA...')),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: _height,
              width: double.infinity,
              child: WebViewWidget(
                key: ValueKey(_generation),
                controller: controller,
                gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                  Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
                },
              ),
            ),
          ),
      ],
    );
  }
}
