import 'dart:async';

import 'package:flutter/foundation.dart';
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
  bool _verified = false;
  bool _opening = false;

  Timer? _expiryTimer;

  @override
  void didUpdateWidget(covariant AndroidCaptchaCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.resetVersion != widget.resetVersion) {
      _expiryTimer?.cancel();
      _verified = false;
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_opening) return;

    _expiryTimer?.cancel();

    setState(() {
      _opening = true;
      _verified = false;
    });

    widget.onToken(null);

    try {
      final token = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(builder: (_) => const AndroidCaptchaPage()),
      );

      if (!mounted) return;

      if (token == null || token.isEmpty) {
        return;
      }

      setState(() {
        _verified = true;
      });

      widget.onToken(token);

      // Refresh the token before Google's
      // two-minute verification limit.
      _expiryTimer = Timer(const Duration(seconds: 90), () {
        if (!mounted) return;

        setState(() {
          _verified = false;
        });

        widget.onToken(null);
      });
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open security verification.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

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
        onTap: _opening || _verified ? null : _verify,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                _verified
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: _verified ? Colors.green : colors.onSurfaceVariant,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _verified ? 'Verification completed' : "I'm not a robot",
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _verified
                          ? 'You can now log in.'
                          : 'Tap to verify with Google',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (_opening)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  Icons.verified_user_outlined,
                  color: colors.primary,
                  size: 26,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AndroidCaptchaPage extends StatefulWidget {
  const AndroidCaptchaPage({super.key});

  @override
  State<AndroidCaptchaPage> createState() => _AndroidCaptchaPageState();
}

class _AndroidCaptchaPageState extends State<AndroidCaptchaPage> {
  WebViewController? _controller;

  bool _loading = true;
  bool _completed = false;

  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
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

      await controller.addJavaScriptChannel(
        'LutoCaptcha',
        onMessageReceived: (message) {
          if (!mounted || _completed) return;

          final token = message.message.trim();

          if (token.isEmpty || token.length > 4096) {
            return;
          }

          _completed = true;

          Navigator.of(context).pop(token);
        },
      );

      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!mounted) return;

            setState(() {
              _loading = true;
              _error = null;
            });
          },

          onPageFinished: (_) {
            if (!mounted) return;

            setState(() {
              _loading = false;
            });
          },

          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame != true) {
              return;
            }

            setState(() {
              _loading = false;
              _error =
                  'Could not load security verification. '
                  'Check your connection and try again.';
            });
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

      if (!mounted) return;

      setState(() {
        _controller = controller;
      });

      await controller.loadRequest(uri);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Unable to start CAPTCHA verification. '
            'Check the backend connection.';
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final controller = _controller;

    if (controller != null) {
      try {
        await controller.reload();
      } catch (_) {
        if (!mounted) return;

        setState(() {
          _loading = false;
          _error = 'Unable to reload verification.';
        });
      }
    } else {
      await _initialize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security verification'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _retry,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload verification',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_loading) const LinearProgressIndicator(),

            Expanded(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_off_rounded, size: 48),
                            const SizedBox(height: 16),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _retry,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : controller == null
                  ? const Center(child: CircularProgressIndicator())
                  : WebViewWidget(controller: controller),
            ),
          ],
        ),
      ),
    );
  }
}
