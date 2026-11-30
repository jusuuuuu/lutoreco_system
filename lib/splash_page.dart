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
  bool get _dark => Theme.of(context).brightness == Brightness.dark;

  Color get _brand => _dark ? const Color(0xFF101C18) : const Color(0xFF526B30);
  static const Color _cream = Color(0xFFFDF4E7);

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
            color: const Color(0xFFFFD5B2),
          ),

          // Cooking utensils.
          _floatingSymbol(
            icon: Icons.restaurant_rounded,
            angle: -0.55,
            progress: progress,
            appearance: 0.22,
            color: const Color(0xFFFFD5B2),
          ),

          // Fresh ingredients.
          _floatingSymbol(
            icon: Icons.eco_rounded,
            angle: 0.78,
            progress: progress,
            appearance: 0.28,
            color: const Color(0xFFDDEABF),
          ),

          // Decorative sparkle.
          _floatingSymbol(
            icon: Icons.auto_awesome_rounded,
            angle: 2.30,
            progress: progress,
            appearance: 0.34,
            color: const Color(0xFFFFD7A4),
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
                  colors: [const Color(0xFF7D9951), const Color(0xFF344C28)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF101C18).withValues(alpha: 0.24),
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
            child: const Text.rich(
              TextSpan(
                text: 'Luto',
                children: [
                  TextSpan(
                    text: 'Reco',
                    style: TextStyle(color: Color(0xFFFFD5B2)),
                  ),
                ],
              ),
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
              'Sarap ng lutong bahay.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.1,
                color: Color(0xFFFFD5B2),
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
              color: Color(0xFFF4F1E8),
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
                  colors: [Color(0xFFB8CF96), Color(0xFFFFD5B2)],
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
      value: SystemUiOverlayStyle(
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
                // Animated olive / forest gradient.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + progress * 0.4, -1),
                      end: const Alignment(1, 1),
                      colors: [
                        Color.lerp(
                          _brand,
                          _dark
                              ? const Color(0xFF0B1511)
                              : const Color(0xFF293F26),
                          backgroundReveal,
                        )!,
                        _brand,
                        Color.lerp(
                          _brand,
                          _dark
                              ? const Color(0xFF304C3B)
                              : const Color(0xFF496334),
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
                              const SizedBox(height: 14),
                              Opacity(
                                opacity: _phase(progress, 0.62, 0.90),
                                child: const Text(
                                  'MADE FOR EVERY KUSINA',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFDDEABF),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2.0,
                                  ),
                                ),
                              ),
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
      math.min(w * 0.56, h * 0.72),
      paint,
    );

    // Large translucent circle near the lower left.
    paint.color = const Color(0xFFE6B18A).withValues(alpha: 0.09 * reveal);

    canvas.drawCircle(
      Offset(w * -0.05, h * (0.76 - progress * 0.04)),
      math.min(w * 0.57, h * 0.72),
      paint,
    );

    // Small accent circle.
    paint.color = const Color(0xFFB8CF96).withValues(alpha: 0.07 * reveal);

    canvas.drawCircle(Offset(w * 0.91, h * 0.94), w * 0.30, paint);

    // Fine decorative orbital lines.
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08 * reveal);

    canvas.drawCircle(Offset(w * 0.97, h * 0.12), w * 0.65, paint);

    canvas.drawCircle(Offset(w * 0.02, h * 0.81), w * 0.66, paint);

    // Culinary botanical accents drawn without image assets.
    final scale = math.min(w, h) * 0.29;

    _sprig(
      canvas,
      Offset(w * 0.08, h * 0.89),
      scale,
      -0.35,
      reveal,
      const Color(0xFFB8CF96),
    );

    _sprig(
      canvas,
      Offset(w * 0.94, h * 0.08),
      scale * 0.85,
      2.65,
      reveal,
      const Color(0xFFE6B18A),
    );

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

  void _sprig(
    Canvas canvas,
    Offset origin,
    double size,
    double angle,
    double reveal,
    Color color,
  ) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);
    canvas.scale(size, size);

    final stem = Paint()
      ..color = color.withValues(alpha: 0.30 * reveal)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.012
      ..strokeCap = StrokeCap.round;

    final stemPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(0.12, -0.5, 0.03, -1);

    canvas.drawPath(stemPath, stem);

    final leaf = Paint()..color = color.withValues(alpha: 0.18 * reveal);

    for (var i = 0; i < 5; i++) {
      final y = -0.18 - i * 0.16;
      final side = i.isEven ? 1.0 : -1.0;

      final path = Path()
        ..moveTo(0.05, y)
        ..quadraticBezierTo(side * 0.26, y - 0.01, side * 0.32, y - 0.23)
        ..quadraticBezierTo(side * 0.09, y - 0.22, 0.05, y)
        ..close();

      canvas.drawPath(path, leaf);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplashBackgroundPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
