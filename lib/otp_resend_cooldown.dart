import 'dart:async';

class OtpResendCooldown {
  OtpResendCooldown(this.onTick);

  final void Function() onTick;

  Timer? _timer;
  DateTime? _deadline;

  int get secondsRemaining {
    final deadline = _deadline;

    if (deadline == null) return 0;

    final milliseconds = deadline.difference(DateTime.now()).inMilliseconds;

    if (milliseconds <= 0) return 0;

    return (milliseconds + 999) ~/ 1000;
  }

  bool get active => secondsRemaining > 0;

  String get label =>
      active ? 'Resend code in ${secondsRemaining}s' : 'Resend code';

  void start({DateTime? deadline}) {
    _timer?.cancel();
    _timer = null;

    _deadline = deadline ?? DateTime.now().add(const Duration(seconds: 60));

    onTick();
    if (!active) return;

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!active) {
        timer.cancel();
        _timer = null;
      }

      onTick();
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
  }
}
