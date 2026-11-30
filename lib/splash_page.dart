import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'session_gate.dart';
import 'luto_logo.dart';

class LutoSplashPage extends StatefulWidget {
  const LutoSplashPage({super.key});

  @override
  State<LutoSplashPage> createState() => _LutoSplashPageState();
}

class _LutoSplashPageState extends State<LutoSplashPage>
    with SingleTickerProviderStateMixin {
  static const Color _brand = Color(0xFFA45639);
  static const Color _cream = Color(0xFFFFF5E9);

  static const Duration _introDuration = Duration(milliseconds: 2300);

  static const Duration _transitionDuration = Duration(milliseconds: 300);

  late final AnimationController _controller;

  bool _started = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(vsync: this, duration: _introDuration);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _openLogin();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_started) return;
    _started = true;

    // Respect the device's reduced-motion accessibility setting.
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openLogin(reducedMotion: true);
        }
      });
    } else {
      _controller.forward();
    }
  }

  void _openLogin({bool reducedMotion = false}) {
    if (!mounted || _leaving) return;

    _leaving = true;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: reducedMotion ? Duration.zero : _transitionDuration,
        pageBuilder: (_, animation, secondaryAnimation) {
          return const SessionGate();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  double _phase(
    double progress,
    double start,
    double end, {
    Curve curve = Curves.easeOutCubic,
  }) {
    final value = ((progress - start) / (end - start))
        .clamp(0.0, 1.0)
        .toDouble();

    return curve.transform(value);
  }

  Widget _floatingSymbol({
    required IconData icon,
    required double angle,
    required double progress,
    required double appearance,
    required Color color,
  }) {
    final reveal = _phase(progress, appearance, appearance + 0.20);

    final radius = 72 + (reveal * 36);

    final movement = angle + (_phase(progress, 0.1, 0.85) * 0.18);

    final x = math.cos(movement) * radius;
    final y = math.sin(movement) * radius;

    return Transform.translate(
      offset: Offset(x, y),
      child: Opacity(
        opacity: reveal,
        child: Transform.scale(
          scale: 0.65 + (reveal * 0.35),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
        ),
      ),
    );
  }

  Widget _brandEmblem(double progress) {
    final logoReveal = _phase(progress, 0.0, 0.28, curve: Curves.easeOutBack);

    final ringReveal = _phase(progress, 0.08, 0.40);

    return SizedBox(
      width: 280,
      height: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Expanding outer ring.
          Opacity(
            opacity: ringReveal,
            child: Transform.scale(
              scale: 0.7 + (ringReveal * 0.3),
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.17),
                  ),
                ),
              ),
            ),
          ),

          // Inner ring.
          Opacity(
            opacity: ringReveal,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
              ),
            ),
          ),

          // Scanner symbol.
          _floatingSymbol(
            icon: Icons.qr_code_scanner_rounded,
            angle: -2.45,
            progress: progress,
            appearance: 0.16,
            color: const Color(0xFFFFE4D0),
          ),

          // Cooking utensils.
          _floatingSymbol(
            icon: Icons.restaurant_rounded,
            angle: -0.55,
            progress: progress,
            appearance: 0.22,
            color: const Color(0xFFFFE4D0),
          ),

          // Fresh ingredients.
          _floatingSymbol(
            icon: Icons.eco_rounded,
            angle: 0.78,
            progress: progress,
            appearance: 0.28,
            color: const Color(0xFFD9E8C7),
          ),

          // Decorative sparkle.
          _floatingSymbol(
            icon: Icons.auto_awesome_rounded,
            angle: 2.30,
            progress: progress,
            appearance: 0.34,
            color: const Color(0xFFFFDDA6),
          ),

          // Main LutoReco chef hat.
          Transform.scale(
            scale: 0.82 + (logoReveal * 0.18),
            child: Container(
              width: 132,
              height: 132,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(38),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.25),
                    Colors.white.withValues(alpha: 0.08),
                  ],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF542318).withValues(alpha: 0.24),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: const LutoLogo(size: 82, withCircle: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _brandText(double progress) {
    final nameReveal = _phase(progress, 0.30, 0.60);

    final taglineReveal = _phase(progress, 0.45, 0.73);

    final descriptionReveal = _phase(progress, 0.55, 0.82);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: nameReveal,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - nameReveal)),
            child: const Text(
              'LutoReco',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.8,
                height: 1.1,
                color: _cream,
              ),
            ),
          ),
        ),

        const SizedBox(height: 15),

        Opacity(
          opacity: taglineReveal,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - taglineReveal)),
            child: const Text(
              'SCAN. DISCOVER. COOK.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.4,
                color: Color(0xFFFFDDC6),
              ),
            ),
          ),
        ),

        const SizedBox(height: 18),

        Opacity(
          opacity: descriptionReveal,
          child: const Text(
            'Your Filipino kitchen companion.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w400,
              color: Color(0xFFFFE9DA),
            ),
          ),
        ),
      ],
    );
  }

  Widget _introIndicator(double progress) {
    final reveal = _phase(progress, 0.35, 0.55);

    final fill = _phase(progress, 0.35, 0.97, curve: Curves.easeInOutCubic);

    return Opacity(
      opacity: reveal,
      child: Container(
        width: 104,
        height: 4,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.17),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fill,
            heightFactor: 1,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFD2AF), Colors.white],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _brand,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _brand,
        body: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final progress = _controller.value;

            final backgroundReveal = _phase(progress, 0, 0.55);

            return Stack(
              fit: StackFit.expand,
              children: [
                // Animated terracotta gradient.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + progress * 0.4, -1),
                      end: const Alignment(1, 1),
                      colors: [
                        Color.lerp(
                          _brand,
                          const Color(0xFF793C2A),
                          backgroundReveal,
                        )!,
                        _brand,
                        Color.lerp(
                          _brand,
                          const Color(0xFFD38A67),
                          backgroundReveal,
                        )!,
                      ],
                      stops: const [0, 0.52, 1],
                    ),
                  ),
                ),

                // Soft animated background artwork.
                IgnorePointer(
                  child: CustomPaint(
                    painter: _SplashBackgroundPainter(progress: progress),
                  ),
                ),

                SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 18,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: 320,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _brandEmblem(progress),

                              const SizedBox(height: 24),

                              _brandText(progress),

                              const SizedBox(height: 56),

                              _introIndicator(progress),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _SplashBackgroundPainter extends CustomPainter {
  final double progress;

  const _SplashBackgroundPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final reveal = Curves.easeOut.transform(
      (progress * 2).clamp(0.0, 1.0).toDouble(),
    );

    final paint = Paint()..style = PaintingStyle.fill;

    // Large warm circle at the upper right.
    paint.color = Colors.white.withValues(alpha: 0.085 * reveal);

    canvas.drawCircle(
      Offset(w * (1.02 - progress * 0.06), h * 0.12),
      w * 0.56,
      paint,
    );

    // Large translucent circle near the lower left.
    paint.color = const Color(0xFFFFD0AD).withValues(alpha: 0.09 * reveal);

    canvas.drawCircle(
      Offset(w * -0.05, h * (0.76 - progress * 0.04)),
      w * 0.57,
      paint,
    );

    // Small accent circle.
    paint.color = const Color(0xFFFFE9D1).withValues(alpha: 0.07 * reveal);

    canvas.drawCircle(Offset(w * 0.91, h * 0.94), w * 0.30, paint);

    // Fine decorative orbital lines.
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08 * reveal);

    canvas.drawCircle(Offset(w * 0.97, h * 0.12), w * 0.65, paint);

    canvas.drawCircle(Offset(w * 0.02, h * 0.81), w * 0.66, paint);

    // Small glowing decorative dots.
    paint.style = PaintingStyle.fill;

    for (int i = 0; i < 16; i++) {
      final x = ((i * 0.173 + 0.12) % 1) * w;

      final y = ((i * 0.217 + 0.05) % 1) * h;

      final movement = math.sin(progress * math.pi * 2 + i) * 5;

      paint.color = const Color(0xFFFFE6CD)
          .withValues(alpha: (0.08 + (i % 3) * 0.035) * reveal);

      canvas.drawCircle(Offset(x, y + movement), 1.5 + (i % 3) * 0.8, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashBackgroundPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
