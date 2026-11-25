import 'package:flutter/material.dart';

class CaptchaCheckbox extends StatelessWidget {
  final ValueChanged<String?> onToken;
  final int resetVersion;
  const CaptchaCheckbox({
    super.key,
    required this.onToken,
    required this.resetVersion,
  });
  @override
  Widget build(BuildContext context) =>
      const Text('CAPTCHA requires the web version of LutoReco.');
}
