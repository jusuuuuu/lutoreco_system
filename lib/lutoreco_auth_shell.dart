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

  static const Color _warmBrown = Color(0xFF97452F);
  static const Color _warmOrange = Color(0xFFB76B49);

  Color get _panelStart =>
      AppColors.isDark ? const Color(0xFF653528) : _warmBrown;

  Color get _panelEnd =>
      AppColors.isDark ? const Color(0xFF8C4B35) : _warmOrange;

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
        const Text(
          'LutoReco',
          style: TextStyle(
            color: Colors.white,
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
        color: const Color(0xFFFFE8D9),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, color: _warmBrown, size: 13),
          const SizedBox(width: 6),
          Text(
            isRegistration
                ? 'START YOUR KITCHEN JOURNEY'
                : 'YOUR KITCHEN COMPANION',
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: _warmBrown,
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
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: Colors.white),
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

  Widget _marketingPanel(
    bool desktop, {
    bool compact = false,
  }) {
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
          // Decorative circles
          // IgnorePointer prevents decorations
          // from interfering with interactions.
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    top: -95,
                    right: -80,
                    child: Container(
                      width: desktop ? 300 : 230,
                      height: desktop ? 300 : 230,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: desktop ? 45 : -90,
                    right: desktop ? 20 : -80,
                    child: Container(
                      width: desktop ? 170 : 220,
                      height: desktop ? 170 : 220,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -70,
                    left: -95,
                    child: Container(
                      width: 235,
                      height: 235,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDBA176).withValues(alpha: 0.21),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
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

                if (!compact) ...[
                  _heroBadge(),
                  const SizedBox(height: 22),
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
                        ? 'Made for every home cook.'
                        : 'Good food starts with what you have.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.85),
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
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.restaurant_menu,
                  size: 16,
                  color: Colors.white,
                ),
              ),

              const SizedBox(width: 10),

              Text(
                isRegistration ? 'Create your account' : 'Welcome back',
                style: TextStyle(
                  color: AppColors.primary,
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

  Widget _rightPanel(
    bool desktop, {
    bool compact = false,
  }) {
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
