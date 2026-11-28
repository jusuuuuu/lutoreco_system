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
  WebViewController? _controller;

  bool _expanded = false;
  bool _verified = false;
  bool _loading = false;

  String? _error;

  Timer? _expiryTimer;
  Timer? _loadingTimer;

  int _generation = 0;

  bool _isCurrent(int generation) {
    return mounted && generation == _generation && _expanded && !_verified;
  }

  @override
  void didUpdateWidget(covariant AndroidCaptchaCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.resetVersion != widget.resetVersion) {
      _generation++;

      _expiryTimer?.cancel();
      _loadingTimer?.cancel();

      _controller = null;
      _expanded = false;
      _verified = false;
      _loading = false;
      _error = null;
    }
  }

  @override
  void dispose() {
    _generation++;

    _expiryTimer?.cancel();
    _loadingTimer?.cancel();

    _controller = null;

    super.dispose();
  }

  void _resetVerification() {
    if (!mounted) return;

    _generation++;

    _expiryTimer?.cancel();
    _loadingTimer?.cancel();

    setState(() {
      _controller = null;
      _expanded = false;
      _verified = false;
      _loading = false;
      _error = null;
    });

    widget.onToken(null);
  }

  void _completeVerification(String token, int generation) {
    if (!_isCurrent(generation)) return;

    if (token.isEmpty || token.length > 4096) {
      return;
    }

    _generation++;

    _loadingTimer?.cancel();
    _expiryTimer?.cancel();

    setState(() {
      _controller = null;
      _expanded = false;
      _verified = true;
      _loading = false;
      _error = null;
    });

    widget.onToken(token);

    // Google tokens have a two-minute lifetime.
    // Reset locally after 90 seconds for safety.
    _expiryTimer = Timer(const Duration(seconds: 90), _resetVerification);
  }

  void _showError(String message, int generation) {
    if (!_isCurrent(generation)) return;

    _loadingTimer?.cancel();

    setState(() {
      _generation++;
      _controller = null;
      _loading = false;
      _error = message;
    });
  }

  Future<void> _openVerification() async {
    if (_loading || _verified) return;

    FocusScope.of(context).unfocus();

    _expiryTimer?.cancel();
    _loadingTimer?.cancel();

    final generation = ++_generation;

    setState(() {
      _controller = null;
      _expanded = true;
      _verified = false;
      _loading = true;
      _error = null;
    });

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

      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!_isCurrent(generation)) return;

            setState(() {
              _loading = true;
              _error = null;
            });
          },

          onPageFinished: (_) async {
            if (!_isCurrent(generation)) return;

            // Adjust only our hosted page's layout.
            // Google's CAPTCHA and challenge remain
            // unchanged.
            try {
              await controller.runJavaScript('''
                (function () {
                  if (document.getElementById(
                    'lutoreco-inline-style'
                  )) return;

                  const style =
                    document.createElement('style');

                  style.id = 'lutoreco-inline-style';

                  style.textContent = `
                    body {
                      margin: 0;
                      padding: 12px 0;
                      background: #ffffff;
                    }

                    .container {
                      margin: 0 auto;
                      width: 100%;
                      max-width: 420px;
                    }

                    .container > .brand,
                    .container > h2,
                    .container > p {
                      display: none;
                    }

                    .captcha-wrapper {
                      margin: 8px auto;
                    }

                    #status {
                      margin: 12px 8px;
                      color: #60544e;
                      line-height: 1.5;
                    }
                  `;

                  document.head.appendChild(style);
                })();
              ''');
            } catch (_) {
              // The original hosted layout remains
              // usable if styling cannot be applied.
            }

            if (!_isCurrent(generation)) return;

            _loadingTimer?.cancel();

            setState(() {
              _loading = false;
            });
          },

          onWebResourceError: (error) {
            if (error.isForMainFrame != true) {
              return;
            }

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

  Widget _collapsedCard(ColorScheme colors) {
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _verified ? Colors.green : colors.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _verified ? null : _openVerification,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                _verified
                    ? Icons.check_circle_rounded
                    : Icons.verified_user_outlined,
                color: _verified ? Colors.green : colors.primary,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _verified
                          ? 'Verification completed'
                          : 'Security verification',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _verified
                          ? 'You can now log in.'
                          : 'Tap to verify with Google',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                _verified ? Icons.check_rounded : Icons.expand_more_rounded,
                color: _verified ? Colors.green : colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorContent(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            color: colors.onSurfaceVariant,
            size: 34,
          ),
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.onSurface),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _openVerification,
              child: const Text('Try again'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _expandedCard(ColorScheme colors) {
    final controller = _controller;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: 14,
              top: 4,
              bottom: 4,
              right: 4,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: colors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Security verification',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Reload verification',
                  onPressed: _loading ? null : _openVerification,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Close verification',
                  onPressed: _resetVerification,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),

          if (_loading) const LinearProgressIndicator(minHeight: 2),

          if (_error != null)
            _errorContent(colors)
          else if (controller == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Loading secure verification...',
                textAlign: TextAlign.center,
              ),
            )
          else
            SizedBox(
              // Allow room for Google's image
              // selection challenge, not just
              // the initial checkbox.
              height: 540,
              width: double.infinity,
              child: WebViewWidget(
                controller: controller,
                gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                  Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
                },
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _loading
                  ? 'Connecting securely to Google...'
                  : 'Complete the verification here '
                        'to continue signing in.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return _expanded ? _expandedCard(colors) : _collapsedCard(colors);
  }
}
