import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'luto_logo.dart';
import 'photo_background.dart';

// =====================================================
// USER DASHBOARD SHELL
// =====================================================

class UserDashboardShell extends StatelessWidget {
  final int selectedIndex;
  final String username;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onLogout;
  final Widget content;

  const UserDashboardShell({
    super.key,
    required this.selectedIndex,
    required this.username,
    required this.onSelectTab,
    required this.onLogout,
    required this.content,
  });

  static const double _desktopBreakpoint = 800;

  static const List<_UserMenuItem> _menuItems = [
    _UserMenuItem('Home', Icons.home_outlined, Icons.home_rounded),
    _UserMenuItem(
      'Scan',
      Icons.photo_camera_outlined,
      Icons.photo_camera_rounded,
    ),
    _UserMenuItem('History', Icons.history_rounded, Icons.history_rounded),
    _UserMenuItem(
      'Profile',
      Icons.person_outline_rounded,
      Icons.person_rounded,
    ),
  ];

  String get _displayName {
    final name = username.trim();
    return name.isEmpty ? 'Home Cook' : name;
  }

  String get _initials {
    final words = _displayName.split(RegExp(r'\s+'));

    if (words.length >= 2) {
      return (String.fromCharCode(words.first.runes.first) +
              String.fromCharCode(words.last.runes.first))
          .toUpperCase();
    }

    return String.fromCharCodes(_displayName.runes.take(2)).toUpperCase();
  }

  String get _greeting {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) {
      return 'Good morning ☀️';
    }

    if (hour >= 12 && hour < 18) {
      return 'Good afternoon 🌤️';
    }

    return 'Good evening 🌙';
  }

  // ===================================================
  // SIDEBAR BRAND
  // ===================================================

  Widget _sidebarBrand() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(19, 23, 16, 30),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(13),
            ),
            child: LutoLogo(
              size: 28,
              withCircle: false,
              foreground: AppColors.onPrimary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Luto',
                children: [
                  TextSpan(
                    text: 'Reco',
                    style: TextStyle(color: AppColors.accent),
                  ),
                ],
              ),
              style: TextStyle(
                color: AppColors.text,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================
  // SIDEBAR NAVIGATION ITEM
  // ===================================================

  Widget _sidebarItem(int index) {
    final item = _menuItems[index];
    final selected = selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: selected ? AppColors.chip : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            onSelectTab(index);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: selected ? AppColors.primary : AppColors.textSoft,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.primary : AppColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===================================================
  // COMPLETE DESKTOP SIDEBAR
  // ===================================================

  Widget _sidebar() {
    return SizedBox(
      width: 215,
      child: Material(
        color: AppColors.surface,
        child: Column(
          children: [
            _sidebarBrand(),

            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (var index = 0; index < _menuItems.length; index++)
                    _sidebarItem(index),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(0, 38),
                    side: BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onLogout,
                  icon: const Icon(Icons.logout_rounded, size: 17),
                  label: const Text('Logout', style: TextStyle(fontSize: 13)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // HEADER ACTION BUTTON
  // ===================================================

  Widget _headerButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
        ),
      ),
    );
  }

  // ===================================================
  // PROFILE AVATAR
  // ===================================================

  Widget _profileAvatar() {
    return Tooltip(
      message: 'Open profile',
      child: Material(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => onSelectTab(3),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: Text(
                _initials,
                style: TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===================================================
  // USER DASHBOARD HEADER
  // ===================================================

  Widget _header(bool desktop) {
    return Container(
      constraints: BoxConstraints(minHeight: desktop ? 86 : 74),
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 26 : 14,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: desktop ? 22 : 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                    letterSpacing: -0.6,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          _headerButton(
            icon: AppColors.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            tooltip: AppColors.isDark ? 'Light mode' : 'Dark mode',
            onPressed: () {
              AppColors.setDark(!AppColors.isDark);
            },
          ),

          const SizedBox(width: 8),

          if (desktop)
            _headerButton(
              icon: Icons.document_scanner_outlined,
              tooltip: 'Scan ingredients',
              onPressed: () => onSelectTab(1),
            )
          else
            _headerButton(
              icon: Icons.logout_rounded,
              tooltip: 'Logout',
              onPressed: onLogout,
            ),

          const SizedBox(width: 8),

          _profileAvatar(),
        ],
      ),
    );
  }

  // ===================================================
  // MOBILE BOTTOM NAVIGATION
  // ===================================================

  Widget _bottomNavigation() {
    return NavigationBar(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.chip,
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelectTab,
      destinations: [
        for (final item in _menuItems)
          NavigationDestination(
            icon: Icon(item.icon, color: AppColors.textSoft),
            selectedIcon: Icon(item.selectedIcon, color: AppColors.primary),
            label: item.label,
          ),
      ],
    );
  }

  // ===================================================
  // RESPONSIVE DASHBOARD LAYOUT
  // ===================================================

  @override
  Widget build(BuildContext context) {
    Theme.of(context);

    final desktop = MediaQuery.sizeOf(context).width >= _desktopBreakpoint;

    final workspace = Column(
      children: [
        _header(desktop),

        Expanded(
          child: PhotoBackground(
            imagePath: AppImages.dashboardBackground,
            child: KeyedSubtree(
              key: ValueKey<int>(selectedIndex),
              child: content,
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: desktop
            ? Row(
                children: [
                  _sidebar(),

                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                  ),

                  Expanded(child: workspace),
                ],
              )
            : workspace,
      ),
      bottomNavigationBar: desktop ? null : _bottomNavigation(),
    );
  }
}

class _UserMenuItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _UserMenuItem(this.label, this.icon, this.selectedIcon);
}

// =====================================================
// HOME PAGE HERO AND KITCHEN OVERVIEW
// =====================================================

class UserHomeOverview extends StatelessWidget {
  final int ingredientCount;
  final int matchCount;
  final bool loading;
  final VoidCallback onScan;

  const UserHomeOverview({
    super.key,
    required this.ingredientCount,
    required this.matchCount,
    required this.loading,
    required this.onScan,
  });

  // ===================================================
  // HOME BANNER
  // ===================================================

  Widget _hero(bool compact) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              AppColors.blendColors(
                const Color(0xFF354B29),
                const Color(0xFF101C18),
              ),
              AppColors.blendColors(
                const Color(0xFF526B30),
                const Color(0xFF304C3B),
              ),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/dishes/chicken_tinola.jpg',
                      key: const ValueKey('dashboard-culinary-photo'),
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      excludeFromSemantics: true,
                      errorBuilder: (_, error, stack) =>
                          const SizedBox.expand(),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            AppColors.blendColors(
                              const Color(0xF02B4126),
                              const Color(0xF0101C18),
                            ),
                            AppColors.blendColors(
                              const Color(0xDA243A25),
                              const Color(0xDA101C18),
                            ),
                            AppColors.blendColors(
                              const Color(0xB51F3020),
                              const Color(0xC0101C18),
                            ),
                          ],
                          stops: const [0, 0.55, 1],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 10,
              child: IgnorePointer(
                child: Icon(
                  Icons.eco_outlined,
                  size: compact ? 62 : 92,
                  color: const Color(0x33FFD5B2),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.all(compact ? 18 : 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE0C2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Kumusta, Kusinero!',
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'Georgia',
                          fontFamilyFallback: ['Noto Serif', 'serif'],
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF354B29),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: compact ? 12 : 20),

                  Text(
                    "What's in your kitchen?",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 23 : 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      height: 1.2,
                    ),
                  ),

                  SizedBox(height: compact ? 7 : 12),

                  const Text(
                    'Take or upload a photo of your '
                    'ingredients to explore Filipino '
                    'dishes you can cook.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  SizedBox(height: compact ? 14 : 24),

                  ElevatedButton.icon(
                    key: const ValueKey('dashboard-scan-action'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFF9F2),
                      foregroundColor: const Color(0xFF354B29),
                      elevation: 0,
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onScan,
                    icon: const Icon(Icons.document_scanner_outlined, size: 18),
                    label: const Text(
                      'Scan ingredients',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // KITCHEN STATISTICS CARD
  // ===================================================

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 143),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.035 + 0.045 * AppColors.transitionProgress,
            ),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),

          const SizedBox(height: 12),

          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              color: AppColors.text,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            description,
            style: TextStyle(fontSize: 11, color: AppColors.textSoft),
          ),
        ],
      ),
    );
  }

  Widget _statistics() {
    final cards = [
      _statCard(
        icon: Icons.kitchen_outlined,
        iconColor: AppColors.primary,
        value: '$ingredientCount',
        title: 'Ingredients',
        description: 'Currently selected',
      ),
      _statCard(
        icon: Icons.menu_book_rounded,
        iconColor: AppColors.accent,
        value: loading ? '—' : '$matchCount',
        title: 'Recipe matches',
        description: 'Matched dishes',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = MediaQuery.sizeOf(context).width < 600;
        final readable = MediaQuery.textScalerOf(context).scale(14) <= 17;

        if (constraints.maxWidth >= 620 ||
            (compact && readable && constraints.maxWidth >= 300)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < cards.length; index++) ...[
                if (index > 0) const SizedBox(width: 12),
                Expanded(child: cards[index]),
              ],
            ],
          );
        }

        return Column(
          children: [
            for (var index = 0; index < cards.length; index++) ...[
              if (index > 0) const SizedBox(height: 10),
              cards[index],
            ],
          ],
        );
      },
    );
  }

  // ===================================================
  // HOME OVERVIEW LAYOUT
  // ===================================================

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hero(MediaQuery.sizeOf(context).width < 600),

        SizedBox(height: MediaQuery.sizeOf(context).width < 600 ? 16 : 26),

        Text(
          'Your kitchen overview',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.text,
          ),
        ),

        const SizedBox(height: 6),

        Text(
          'A quick look at what you can cook today',
          style: TextStyle(fontSize: 13, color: AppColors.textSoft),
        ),

        const SizedBox(height: 16),

        _statistics(),
      ],
    );
  }
}
