import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'api_client.dart';

@JS('lutoCaptcha.mount')
external void _mountCaptcha(
  web.HTMLDivElement element,
  JSString siteKey,
  JSString size,
  JSFunction callback,
);

@JS('lutoCaptcha.reset')
external void _resetCaptcha(web.HTMLDivElement element);

class CaptchaCheckbox extends StatefulWidget {
  final ValueChanged<String?> onToken;
  final int resetVersion;
  const CaptchaCheckbox({
    super.key,
    required this.onToken,
    required this.resetVersion,
  });
  @override
  State<CaptchaCheckbox> createState() => _CaptchaCheckboxState();
}

class _CaptchaCheckboxState extends State<CaptchaCheckbox> {
  web.HTMLDivElement? _element;
  late Future<String> _siteKey;

  @override
  void initState() {
    super.initState();
    _siteKey = _loadKey();
  }

  Future<String> _loadKey() async {
    final response = await http
        .get(Uri.parse('${ApiClient.baseUrl}/api/auth/captcha-config'))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('CAPTCHA configuration unavailable');
    }
    final key = (jsonDecode(response.body) as Map)['site_key'] as String;
    if (key.isEmpty) throw Exception('CAPTCHA key missing');
    return key;
  }

  @override
  void didUpdateWidget(covariant CaptchaCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final element = _element;
    if (oldWidget.resetVersion != widget.resetVersion && element != null) {
      _resetCaptcha(element);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _siteKey,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () {
            setState(() {
              _siteKey = _loadKey();
            });
          },
          child: const Text('CAPTCHA unavailable. Retry'),
        );
      }
      if (!snapshot.hasData) return const Text('Loading CAPTCHA...');
      return LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 304;
          return SizedBox(
            width: compact ? 164 : 304,
            height: compact ? 145 : 80,
            child: HtmlElementView.fromTagName(
              key: ValueKey(compact),
              tagName: 'div',
              onElementCreated: (object) {
                final element = object as web.HTMLDivElement;
                _element = element;
                _mountCaptcha(
                  element,
                  snapshot.data!.toJS,
                  (compact ? 'compact' : 'normal').toJS,
                  ((JSString? token) {
                    if (mounted && _element == element) {
                      widget.onToken(token?.toDart);
                    }
                  }).toJS,
                );
              },
            ),
          );
        },
      );
    },
  );
}
