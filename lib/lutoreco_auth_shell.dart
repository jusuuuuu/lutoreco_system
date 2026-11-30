import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'luto_logo.dart';

class LutoRecoAuthShell extends StatelessWidget {
  final bool isRegistration;
  final VoidCallback onSwitch;
  final Widget child;

  const LutoRecoAuthShell({
    super.key,
    required this.isRegistration,
    required this.onSwitch,
    required this.child,
  });

  static const _ink = Color(0xFF263B24);
  static const _cream = Color(0xFFFFF9F2);
  static const _copper = Color(0xFFFFD5B2);

  Color get _panelStart =>
      AppColors.blendColors(const Color(0xFF354B29), const Color(0xFF101C18));

  Color get _panelEnd =>
      AppColors.blendColors(const Color(0xFF233A24), const Color(0xFF1C2C25));

  // ============================================
  // LUTORECO LOGO
  // ============================================

  Widget _brand() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.17),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: const LutoLogo(size: 26, withCircle: false),
        ),
        const SizedBox(width: 10),
        const Text.rich(
          TextSpan(
            text: 'Luto',
            children: [
              TextSpan(
                text: 'Reco',
                style: TextStyle(color: _copper),
              ),
            ],
          ),
          style: TextStyle(
            color: _cream,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }

  // ============================================
  // BRAND BADGE
  // ============================================

  Widget _heroBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE0C2),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, color: _ink, size: 13),
          const SizedBox(width: 6),
          Text(
            isRegistration ? 'Maligayang pagdating!' : 'Tara, magluto tayo!',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFamily: 'Georgia',
              fontFamilyFallback: ['Noto Serif', 'serif'],
              fontStyle: FontStyle.italic,
              letterSpacing: 0.1,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // BENEFIT ITEM
  // ============================================

  Widget _benefit({required IconData icon, required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _copper.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: _copper),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // LEFT BRANDING PANEL
  // ============================================

  Widget _marketingPanel(bool desktop, {bool compact = false}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_panelStart, _panelEnd],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Local recipe photography with a contrast-preserving overlay.
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/dishes/chicken_adobo.jpg',
                    key: const ValueKey('auth-culinary-photo'),
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    excludeFromSemantics: true,
                    errorBuilder: (_, error, stack) => const SizedBox.expand(),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xE6172519),
                          const Color(0xC218281C),
                          const Color(0xB01A2A1F),
                        ],
                        stops: const [0, 0.52, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 12,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(desktop ? 136 : 92, desktop ? 136 : 92),
                painter: const _CulinarySprigPainter(),
              ),
            ),
          ),

          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: desktop ? 40 : (compact ? 20 : 25),
              vertical: desktop ? 38 : (compact ? 14 : 21),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _brand(),

                if (desktop)
                  const Spacer()
                else
                  SizedBox(height: compact ? 12 : 23),

                if (!compact) ...[_heroBadge(), const SizedBox(height: 22)],
                if (compact) ...[
                  Text(
                    isRegistration
                        ? 'Maligayang pagdating!'
                        : 'Tara, magluto tayo!',
                    style: const TextStyle(
                      color: _copper,
                      fontSize: 13,
                      fontFamily: 'Georgia',
                      fontFamilyFallback: ['Noto Serif', 'serif'],
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                Text(
                  isRegistration
                      ? 'Less waste.\nMore good food.'
                      : 'Cook what you\nalready have.',
                  style: TextStyle(
                    fontSize: desktop ? 35 : (compact ? 23 : 28),
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.3,
                    color: Colors.white,
                  ),
                ),

                SizedBox(height: compact ? 7 : 14),

                Text(
                  isRegistration
                      ? 'Find new ways to turn the ingredients '
                            'in your kitchen into delicious Filipino meals.'
                      : 'Snap a photo or select your ingredients. '
                            'Explore Filipino dishes you can make '
                            'and see what you still need.',
                  style: TextStyle(
                    fontSize: desktop ? 14 : 12,
                    height: 1.6,
                    color: Colors.white.withValues(alpha: 0.95),
                  ),
                ),

                if (desktop) ...[
                  const SizedBox(height: 30),

                  if (isRegistration) ...[
                    _benefit(
                      icon: Icons.eco_outlined,
                      text: 'Make the most of your ingredients',
                    ),
                    _benefit(
                      icon: Icons.restaurant_menu,
                      text: 'Find dishes that fit your kitchen',
                    ),
                    _benefit(
                      icon: Icons.favorite_outline,
                      text: 'Keep your favorite recipes close',
                    ),
                  ] else ...[
                    _benefit(
                      icon: Icons.camera_alt_outlined,
                      text: 'Capture ingredients with your camera',
                    ),
                    _benefit(
                      icon: Icons.menu_book_outlined,
                      text: 'Explore ingredient-matched recipes',
                    ),
                    _benefit(
                      icon: Icons.tips_and_updates_outlined,
                      text: 'View complete ingredients and cooking steps',
                    ),
                  ],

                  const Spacer(),

                  Text(
                    isRegistration
                        ? 'Lutong may pagmamahal.'
                        : 'Sarap ng lutong bahay.',
                    style: TextStyle(
                      fontSize: 15,
                      fontFamily: 'Georgia',
                      fontFamilyFallback: ['Noto Serif', 'serif'],
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w500,
                      color: _copper,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // FORM CONTENT
  // SIGN IN / CREATE ACCOUNT TABS REMOVED
  // ============================================

  Widget _formContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Small welcome indicator
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.restaurant_menu,
                  size: 16,
                  color: AppColors.accent,
                ),
              ),

              const SizedBox(width: 10),

              Text(
                isRegistration ? 'Create your account' : 'Sign in to LutoReco',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Login or Registration form
          child,
        ],
      ),
    );
  }

  // ============================================
  // RIGHT FORM PANEL
  // ============================================

  Widget _rightPanel(bool desktop, {bool compact = false}) {
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 38 : (compact ? 20 : 25),
        vertical: desktop ? 32 : (compact ? 18 : 28),
      ),
      child: Center(child: _formContent()),
    );

    return ColoredBox(
      color: AppColors.surface,
      child: desktop ? SingleChildScrollView(child: content) : content,
    );
  }

  // ============================================
  // RESPONSIVE PAGE LAYOUT
  // ============================================

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final desktop = MediaQuery.sizeOf(context).width >= 1000;
    final compact = MediaQuery.sizeOf(context).width < 600;

    final page = desktop
        ? SizedBox(
            height: isRegistration ? 800 : 690,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 48, child: _marketingPanel(true)),
                Expanded(flex: 52, child: _rightPanel(true)),
              ],
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _marketingPanel(false, compact: compact),
              _rightPanel(false, compact: compact),
            ],
          );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: desktop ? 20 : 0,
            vertical: desktop ? 20 : 0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(desktop ? 26 : 0),
                child: page,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Static botanical line art without additional assets.
class _CulinarySprigPainter extends CustomPainter {
  const _CulinarySprigPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 100, size.height / 100);

    final ink = Paint()
      ..color = const Color(0x66FFD5B2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final stem = Path()
      ..moveTo(25, 90)
      ..quadraticBezierTo(60, 60, 78, 8);

    canvas.drawPath(stem, ink);

    final veinInk = Paint()
      ..color = const Color(0x38FFD5B2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 4; i++) {
      final x = 36.0 + i * 10;
      final y = 76.0 - i * 16;
      final side = i.isEven ? -1.0 : 1.0;

      final leaf = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + side * 22, y - 2, x + side * 16, y - 26)
        ..quadraticBezierTo(x - side * 3, y - 18, x, y)
        ..close();

      canvas.drawPath(leaf, ink);

      final vein = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + side * 9, y - 11, x + side * 16, y - 26);

      canvas.drawPath(vein, veinInk);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CulinarySprigPainter oldDelegate) => false;
}
