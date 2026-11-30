import 'app_navigation.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'admin_account_tools.dart';
import 'admin_recipe_form.dart';
import 'dish_image.dart';
import 'app_theme.dart';
import 'login_page.dart';
import 'luto_logo.dart';
import 'logout_confirmation_dialog.dart';

enum _AdminSection { overview, recipes, users, reports, settings }

class _AdminMenuItem {
  final _AdminSection section;
  final String label;
  final IconData icon;

  const _AdminMenuItem(this.section, this.label, this.icon);
}

class AdminDashboardPage extends StatefulWidget {
  final VoidCallback? onThemeChanged;
  final VoidCallback? onLogout;

  final int? webSection;

  const AdminDashboardPage({
    super.key,
    this.onThemeChanged,
    this.onLogout,
    this.webSection,
  });

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  static const double _desktopBreakpoint = 850;

  static const Color _forestDark = Color(0xFF354B29);
  static const Color _forestLight = Color(0xFF526B30);

  static const List<_AdminMenuItem> _menu = [
    _AdminMenuItem(
      _AdminSection.overview,
      'Overview',
      Icons.dashboard_outlined,
    ),
    _AdminMenuItem(_AdminSection.recipes, 'Recipes', Icons.menu_book_outlined),
    _AdminMenuItem(_AdminSection.users, 'Users', Icons.people_outline_rounded),
    _AdminMenuItem(_AdminSection.reports, 'Reports', Icons.bar_chart_rounded),
    _AdminMenuItem(_AdminSection.settings, 'Settings', Icons.settings_outlined),
  ];

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchController = TextEditingController();

  _AdminSection _selectedSection = _AdminSection.overview;
  String _searchQuery = '';
  String _recipeCategory = 'All';

  Timer? _greetingTimer;
  late String _greeting;

  bool _loading = true;
  String? _loadError;

  Map<String, int> _counts = const {'recipes': 0, 'users': 0};
  List<JsonMap> _recentActivity = [];

  List<AdminRecipeItem> _recipes = [];

  List<AdminUserItem> _users = [];
  JsonMap _reports = const {};

  @override
  void initState() {
    super.initState();

    _selectedSection = _AdminSection.values[widget.webSection ?? 0];

    _greeting = _greetingFor(DateTime.now());
    _greetingTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final updated = _greetingFor(DateTime.now());
      if (updated != _greeting) {
        setState(() => _greeting = updated);
      }
    });
    _loadAllData();
  }

  @override
  void dispose() {
    _greetingTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final results = await Future.wait([
        ApiClient.getAdminOverview(),
        ApiClient.getAdminRecipes(),

        ApiClient.getAdminUsers(),
        ApiClient.getAdminReports(),
      ]);

      if (!mounted) return;

      final overview = results[0] as JsonMap;
      final rawCounts = overview['counts'] as JsonMap? ?? {};
      final rawActivity =
          overview['recent_activity'] as List<dynamic>? ?? const [];

      setState(() {
        _counts = {
          'recipes': (rawCounts['recipes'] as num?)?.toInt() ?? 0,

          'users': (rawCounts['users'] as num?)?.toInt() ?? 0,
        };
        _recentActivity = rawActivity
            .map((e) => JsonMap.from(e as Map))
            .toList();
        _recipes = results[1] as List<AdminRecipeItem>;

        _users = results[2] as List<AdminUserItem>;
        _reports = results[3] as JsonMap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  String _greetingFor(DateTime time) {
    if (time.hour >= 5 && time.hour < 12) return 'Good morning ☀️';
    if (time.hour >= 12 && time.hour < 18) return 'Good afternoon 🌤️';
    return 'Good evening 🌙';
  }

  String get _sectionTitle {
    for (final item in _menu) {
      if (item.section == _selectedSection) return item.label;
    }
    return 'Overview';
  }

  @override
  void didUpdateWidget(covariant AdminDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final index = widget.webSection;

    if (index != null && index != _selectedSection.index) {
      _changeSection(_AdminSection.values[index], fromRouter: true);
    }
  }

  void _changeSection(
    _AdminSection section, {
    bool fromDrawer = false,
    bool fromRouter = false,
  }) {
    if (!fromRouter &&
        AppNavigation.web?.selectSection('admin', section.index) == true) {
      if (fromDrawer) Navigator.of(context).pop();

      return;
    }

    if (_selectedSection != section) {
      FocusManager.instance.primaryFocus?.unfocus();

      setState(() {
        _selectedSection = section;
        _searchQuery = '';
        _searchController.clear();
        _recipeCategory = 'All';
      });
    }

    if (fromDrawer) {
      Navigator.of(context).pop();
    }
  }

  void _toggleTheme() {
    if (widget.onThemeChanged != null) {
      widget.onThemeChanged!();
    } else {
      AppColors.setDark(!AppColors.isDark);
    }
    if (mounted) setState(() {});
  }

  Future<void> _logout() async {
    final confirmed = await showLogoutConfirmation(context);

    if (!mounted || !confirmed) return;

    if (widget.onLogout != null) {
      widget.onLogout!();
      return;
    }

    await ApiClient.logout();
    if (!mounted) return;

    if (AppNavigation.signOut()) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (context) => const LoginPage()),
      (route) => false,
    );
  }

  // ===================================================
  // SHARED TEXT AND PANEL DESIGN
  // ===================================================

  Widget _pageHeading(String title, String subtitle, {Widget? trailing}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  color: AppColors.textSoft,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing],
      ],
    );
  }

  Widget _panel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(20),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.blendColors(
              const Color(0x0B593E32),
              const Color(0x19000000),
            ),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionHeader(String title, {String? subtitle, Widget? action}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(color: AppColors.textSoft, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        ?action,
      ],
    );
  }

  // ===================================================
  // OVERVIEW HERO & STATS
  // ===================================================

  Widget _overviewHero() {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.blendColors(_forestDark, const Color(0xFF101C18)),
            AppColors.blendColors(_forestLight, const Color(0xFF304C3B)),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -50,
              child: IgnorePointer(
                child: Container(
                  width: 230,
                  height: 230,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x18FFD5B2),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -135,
              left: -65,
              child: IgnorePointer(
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x10FFD5B2),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 18 : 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE0C2),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Text(
                      'LUTORECO ADMIN WORKSPACE',
                      style: TextStyle(
                        color: Color(0xFF354B29),
                        fontSize: 10,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 10 : 17),
                  Text(
                    'Your kitchen, organized.',
                    style: TextStyle(
                      fontSize: compact ? 23 : 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Manage recipes and user accounts '
                    'stored in PostgreSQL that power LutoReco.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: Color(0xFFFFF9F2),
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 20),
                  ElevatedButton.icon(
                    onPressed: () => _changeSection(_AdminSection.recipes),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('Manage recipes'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFF9F2),
                      foregroundColor: _forestDark,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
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

  Widget _statCard({
    required String value,
    required String label,
    required String description,
    required IconData icon,
    required bool warmAccent,
  }) {
    return _panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: warmAccent ? AppColors.accentSoft : AppColors.chip,
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              color: warmAccent ? AppColors.accent : AppColors.primary,
              size: 21,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: AppColors.textSoft,
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewStats() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final compact = MediaQuery.sizeOf(context).width < 600;
        final readable = MediaQuery.textScalerOf(context).scale(14) <= 17;

        final columns =
            constraints.maxWidth >= 350 ||
                (compact && readable && constraints.maxWidth >= 300)
            ? 2
            : 1;
        final cardWidth =
            (constraints.maxWidth - (columns - 1) * gap) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: cardWidth,
              child: _statCard(
                value: '${_counts['recipes'] ?? _recipes.length}',
                label: 'Total recipes',
                description: 'Filipino dishes in database',
                icon: Icons.menu_book_outlined,
                warmAccent: false,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _statCard(
                value: '${_counts['users'] ?? _users.length}',
                label: 'Registered users',
                description: MediaQuery.sizeOf(context).width < 600
                    ? 'LutoReco accounts'
                    : 'Accounts in lutoreco.users',
                icon: Icons.people_outline_rounded,
                warmAccent: true,
              ),
            ),
          ],
        );
      },
    );
  }

  // ===================================================
  // RECIPES CRUD & LIST ROW
  // ===================================================

  Widget _recipeRow(AdminRecipeItem recipe, {bool showActions = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openRecipeDetail(recipe),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: recipe.imageUrl == null || recipe.imageUrl!.isEmpty
                    ? Icon(
                        Icons.restaurant_menu_rounded,
                        color: AppColors.accent,
                        size: 22,
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: DishImage(
                          recipe.imageUrl!,
                          errorBuilder: (context, error, stack) => Icon(
                            Icons.restaurant_menu_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.dishName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      recipe.category,
                      style: TextStyle(fontSize: 11, color: AppColors.textSoft),
                    ),
                  ],
                ),
              ),
              if (showActions) ...[
                IconButton(
                  tooltip: 'Edit recipe',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: AppColors.accent,
                  ),
                  onPressed: () => _openRecipeForm(existing: recipe),
                ),
                IconButton(
                  tooltip: 'Delete recipe',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: AppColors.error,
                  ),
                  onPressed: () => _confirmDeleteRecipe(recipe),
                ),
              ] else
                Icon(Icons.chevron_right_rounded, color: AppColors.textSoft),
            ],
          ),
        ),
      ),
    );
  }

  void _openRecipeDetail(AdminRecipeItem recipe) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(recipe.dishName),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Category: ${recipe.category}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  recipe.description.isEmpty
                      ? 'No description added yet.'
                      : recipe.description,
                ),
                if (recipe.instructions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Instructions:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    recipe.instructions,
                    style: const TextStyle(fontSize: 12, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _openRecipeForm(existing: recipe);
              },
              child: const Text('Edit'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openRecipeForm({AdminRecipeItem? existing}) async {
    final saved = await showAdminRecipeForm(context, existing);
    if (!mounted || !saved) return;
    _showSnack(existing == null ? 'Dish added!' : 'Dish updated!');
    await _loadAllData();
  }

  Future<void> _confirmDeleteRecipe(AdminRecipeItem recipe) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete recipe?'),
        content: Text('Delete "${recipe.dishName}" from the database?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await ApiClient.deleteAdminRecipe(recipe.dishId);
      _showSnack('Deleted ${recipe.dishName}.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // ===================================================
  // OVERVIEW PANELS
  // ===================================================

  Widget _recentRecipesPanel() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Recipe library',
            subtitle: 'Latest dishes in PostgreSQL',
            action: TextButton(
              onPressed: () => _changeSection(_AdminSection.recipes),
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: 13),
          if (_recipes.isEmpty)
            Text(
              'No dishes found in database.',
              style: TextStyle(color: AppColors.textSoft, fontSize: 13),
            )
          else
            for (final recipe in _recipes.take(5)) _recipeRow(recipe),
        ],
      ),
    );
  }

  Widget _activityPanel() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Recent scan activity',
            subtitle: 'Latest ingredient scans by users',
          ),
          const SizedBox(height: 16),
          if (_recentActivity.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 36,
                      color: AppColors.textSoft,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No ingredient scans recorded yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final item in _recentActivity)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  width: MediaQuery.sizeOf(context).width < 600
                      ? double.infinity
                      : null,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Scan #${item['history_id']} • ${item['username']}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Detected: ${item['items']}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _overviewPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageHeading(
          'Dashboard overview',
          MediaQuery.sizeOf(context).width < 600
              ? 'Live summary of LutoReco activity.'
              : 'Live summary of your LutoReco PostgreSQL database.',
          trailing: IconButton(
            tooltip: 'Refresh data',
            onPressed: _loadAllData,
            icon: Icon(Icons.refresh_rounded, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 21),
        _overviewHero(),
        const SizedBox(height: 23),
        _sectionHeader(
          'At a glance',
          subtitle: 'Live record counts from PostgreSQL',
        ),
        const SizedBox(height: 13),
        _overviewStats(),
        const SizedBox(height: 25),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 730) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _recentRecipesPanel()),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: _activityPanel()),
                ],
              );
            }

            return Column(
              children: [
                _recentRecipesPanel(),
                const SizedBox(height: 14),
                _activityPanel(),
              ],
            );
          },
        ),
      ],
    );
  }

  // ===================================================
  // SHARED SEARCH FIELD
  // ===================================================

  Widget _searchField(String hint) {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _searchQuery = value.trim().toLowerCase());
      },
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                    _searchQuery = '';
                  });
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
    );
  }

  // ===================================================
  // RECIPES PAGE
  // ===================================================

  Widget _recipesPage() {
    final categories = <String>{
      'All',
      ..._recipes.map((r) => r.category).where((c) => c.isNotEmpty),
    }.toList();

    final filtered = _recipes.where((recipe) {
      final matchesSearch =
          recipe.dishName.toLowerCase().contains(_searchQuery) ||
          recipe.category.toLowerCase().contains(_searchQuery);
      final matchesCategory =
          !categories.contains(_recipeCategory) ||
          _recipeCategory == 'All' ||
          recipe.category == _recipeCategory;
      return matchesSearch && matchesCategory;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageHeading(
          'Recipe management',
          MediaQuery.sizeOf(context).width < 600
              ? 'Manage your Filipino recipe library.'
              : 'Add, edit, or remove Filipino dishes in lutoreco.filipino_dish.',
          trailing: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => _openRecipeForm(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add dish'),
          ),
        ),
        const SizedBox(height: 22),
        _searchField('Search recipes...'),
        const SizedBox(height: 16),
        if (MediaQuery.sizeOf(context).width < 600)
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Recipe category'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: categories.contains(_recipeCategory)
                    ? _recipeCategory
                    : 'All',
                dropdownColor: AppColors.surface,
                items: [
                  for (final category in categories)
                    DropdownMenuItem<String>(
                      value: category,
                      child: Text(
                        category == 'All' ? 'All categories' : category,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _recipeCategory = value);
                  }
                },
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final category in categories)
                ChoiceChip(
                  label: Text(category),
                  selected: _recipeCategory == category,
                  onSelected: (_) {
                    setState(() => _recipeCategory = category);
                  },
                ),
            ],
          ),
        const SizedBox(height: 18),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Filipino dishes',
                subtitle: '${filtered.length} recipes displayed',
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 25),
                  child: Center(
                    child: Text(
                      'No matching recipes found.',
                      style: TextStyle(color: AppColors.textSoft),
                    ),
                  ),
                )
              else
                for (final recipe in filtered)
                  _recipeRow(recipe, showActions: true),
            ],
          ),
        ),
      ],
    );
  }

  // ===================================================
  // USERS PAGE
  // ===================================================

  bool _userActionBusy = false;

  Future<void> _manageUser(AdminUserItem user, {required bool delete}) async {
    if (_userActionBusy || user.role != 'user') return;
    final verb = delete
        ? 'Delete'
        : user.isBanned
        ? 'Unban'
        : 'Ban';
    setState(() => _userActionBusy = true);
    try {
      final ok = await confirmUserAction(
        context,
        title: '$verb ${user.username}?',
        message: delete
            ? 'This permanently removes this account and its scan and recommendation records. This cannot be undone.'
            : user.isBanned
            ? 'This user will be able to log in again.'
            : 'This user will not be able to log in until you unban them.',
        action: 'Yes, ${verb.toLowerCase()} user',
        destructive: delete || !user.isBanned,
      );
      if (!mounted || !ok) return;
      if (delete) {
        await ApiClient.deleteUser(user.userId);
      } else {
        await ApiClient.setUserBanned(user.userId, !user.isBanned);
      }
      if (!mounted) return;
      _showSnack(
        delete
            ? 'User deleted.'
            : user.isBanned
            ? 'User unbanned.'
            : 'User banned.',
      );
      await _loadAllData();
    } catch (e) {
      if (mounted) _showSnack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _userActionBusy = false);
    }
  }

  Widget _usersPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageHeading(
          'User management',
          'Manage registered accounts and account access.',
        ),
        const SizedBox(height: 22),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Accounts',
                subtitle: '${_users.length} registered users',
              ),
              const SizedBox(height: 16),
              if (_users.isEmpty) const Text('No registered users.'),
              for (final user in _users)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.chip,
                              child: Text(
                                user.username.isNotEmpty
                                    ? user.username[0].toUpperCase()
                                    : 'U',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.username,
                                    style: TextStyle(
                                      color: AppColors.text,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${user.email} • ${user.scanCount} scans',
                                    style: TextStyle(
                                      color: AppColors.textSoft,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: user.role == 'admin'
                                    ? AppColors.accentSoft
                                    : user.isBanned
                                    ? AppColors.error.withValues(alpha: 0.10)
                                    : AppColors.goodSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                user.role == 'admin'
                                    ? 'ADMIN'
                                    : user.isBanned
                                    ? 'BANNED'
                                    : 'ACTIVE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: user.role == 'admin'
                                      ? AppColors.accent
                                      : user.isBanned
                                      ? AppColors.error
                                      : AppColors.good,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (user.role == 'user')
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  foregroundColor: user.isBanned
                                      ? AppColors.good
                                      : AppColors.accent,
                                ),
                                onPressed: _userActionBusy
                                    ? null
                                    : () => _manageUser(user, delete: false),
                                icon: Icon(
                                  user.isBanned
                                      ? Icons.check_circle_outline
                                      : Icons.block,
                                  size: 17,
                                ),
                                label: Text(
                                  user.isBanned ? 'Unban user' : 'Ban user',
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  foregroundColor: AppColors.error,
                                ),
                                onPressed: _userActionBusy
                                    ? null
                                    : () => _manageUser(user, delete: true),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 17,
                                ),
                                label: const Text('Delete'),
                              ),
                            ],
                          )
                        else
                          Text(
                            'Protected administrator account',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.textSoft,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ===================================================
  // REPORTS PAGE
  // ===================================================

  Widget _reportsPage() {
    final totalScans = (_reports['total_scans'] as num?)?.toInt() ?? 0;
    final byCategory =
        (_reports['dishes_by_category'] as List<dynamic>? ?? const [])
            .map((e) => JsonMap.from(e as Map))
            .toList();
    final topIngredients =
        (_reports['top_ingredients'] as List<dynamic>? ?? const [])
            .map((e) => JsonMap.from(e as Map))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageHeading(
          'Reports and activity',
          'Database analytics across dishes and ingredient scans.',
        ),
        const SizedBox(height: 22),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Dishes by category',
                subtitle: 'Total scans recorded: $totalScans',
              ),
              const SizedBox(height: 16),
              for (final row in byCategory)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        row['category'].toString(),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      Text(
                        '${row['total']} dishes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Most scanned ingredients',
                subtitle: 'From lutoreco.detected_ingredient',
              ),
              const SizedBox(height: 16),
              if (topIngredients.isEmpty)
                Text(
                  'No scan detections recorded yet.',
                  style: TextStyle(color: AppColors.textSoft, fontSize: 13),
                )
              else
                for (final row in topIngredients)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          row['ingredient_name'].toString(),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        Text(
                          '${row['detections']}x',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  // ===================================================
  // SETTINGS PAGE
  // ===================================================

  Widget _settingsPage() {
    final user = ApiClient.currentUser;
    Widget detail(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.textSoft, fontSize: 12),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageHeading(
          'Admin settings',
          'Manage your profile, appearance, and account actions.',
        ),
        const SizedBox(height: 22),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Account Information',
                subtitle: 'Administrator profile details',
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.person_outline, color: AppColors.accent),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Administrator account',
                          style: TextStyle(
                            color: AppColors.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Signed-in administrator',
                          style: TextStyle(
                            color: AppColors.textSoft,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: AppColors.border),
              detail(
                'Username',
                user?.username ?? 'Unavailable — sign in again',
              ),
              detail(
                'Email address',
                user?.email ?? 'Unavailable — sign in again',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader('Appearance', subtitle: 'LutoReco theme settings'),
              const SizedBox(height: 17),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    AppColors.isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    color: AppColors.accent,
                  ),
                  title: const Text(
                    'Dark mode',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Switch between light and dark themes.'),
                  value: AppColors.isDark,
                  onChanged: (_) => _toggleTheme(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Account Security',
                subtitle: 'Protect your administrator account.',
              ),
              const SizedBox(height: 15),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: _changeAdminPassword,
                icon: const Icon(Icons.lock_outline),
                label: const Text('Change password'),
              ),
              const SizedBox(height: 12),
              Text(
                'Email verification is required to change your password.',
                style: TextStyle(color: AppColors.textSoft, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Account actions',
                subtitle: 'End your current session.',
              ),
              const SizedBox(height: 15),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log out'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _changeAdminPassword() async {
    final changed = await showAdminPasswordChange(context);
    if (!mounted || !changed) return;
    await ApiClient.logout();
    if (!mounted) return;
    if (widget.onLogout != null) {
      widget.onLogout!();
      return;
    }
    if (AppNavigation.signOut()) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (route) => false,
    );
    _showSnack('Password changed. Please sign in with your new password.');
  }

  // ===================================================
  // SECTION ROUTER
  // ===================================================

  Widget _currentPage() {
    switch (_selectedSection) {
      case _AdminSection.overview:
        return _overviewPage();
      case _AdminSection.recipes:
        return _recipesPage();
      case _AdminSection.users:
        return _usersPage();
      case _AdminSection.reports:
        return _reportsPage();
      case _AdminSection.settings:
        return _settingsPage();
    }
  }

  // ===================================================
  // SIDEBAR & HEADER
  // ===================================================

  Widget _sidebarBrand() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 22, 14, 28),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: LutoLogo(
              size: 28,
              withCircle: false,
              foreground: AppColors.onPrimary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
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
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  'ADMIN PANEL',
                  style: TextStyle(
                    color: AppColors.accent,
                    letterSpacing: 1.2,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(_AdminMenuItem item, {required bool inDrawer}) {
    final selected = _selectedSection == item.section;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? AppColors.chip : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => _changeSection(item.section, fromDrawer: inDrawer),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 20,
                  color: selected ? AppColors.primary : AppColors.textSoft,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? AppColors.primary : AppColors.text,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sidebar({required bool inDrawer}) {
    return Container(
      width: 230,
      color: AppColors.surface,
      child: Column(
        children: [
          _sidebarBrand(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'MAIN MENU',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSoft,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final item in _menu)
                  _sidebarItem(item, inDrawer: inDrawer),
              ],
            ),
          ),
          Divider(color: AppColors.border, height: 1),
          Padding(
            padding: const EdgeInsets.all(15),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Log out'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerIcon({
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
            width: 41,
            height: 41,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: AppColors.accent),
          ),
        ),
      ),
    );
  }

  Widget _topHeader(bool desktop) {
    final rawName = (ApiClient.currentUser?.username ?? '').trim();
    final initials = rawName.length >= 2
        ? rawName.substring(0, 2).toUpperCase()
        : 'AD';

    return Container(
      color: AppColors.background,
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 25 : 14,
        vertical: 14,
      ),
      child: Row(
        children: [
          if (!desktop) ...[
            IconButton(
              tooltip: 'Open admin menu',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: Icon(Icons.menu_rounded, color: AppColors.text),
            ),
            const SizedBox(width: 5),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desktop ? 'Admin / $_sectionTitle' : _sectionTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: desktop ? 20 : 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          _headerIcon(
            icon: AppColors.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            tooltip: AppColors.isDark ? 'Light mode' : 'Dark mode',
            onPressed: _toggleTheme,
          ),
          const SizedBox(width: 9),
          if (!desktop) ...[
            _headerIcon(
              icon: Icons.logout_rounded,
              tooltip: 'Logout',
              onPressed: _logout,
            ),
            const SizedBox(width: 9),
          ],
          Tooltip(
            message: 'Admin settings',
            child: Material(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _changeSection(_AdminSection.settings),
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Center(
                    child: Text(
                      initials,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mainContent() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'Loading admin workspace...',
              style: TextStyle(color: AppColors.textSoft),
            ),
          ],
        ),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 42,
                color: AppColors.error,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.text),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadAllData,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      key: ValueKey<_AdminSection>(_selectedSection),
      primary: false,
      padding: const EdgeInsets.fromLTRB(18, 23, 18, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: SizedBox(width: double.infinity, child: _currentPage()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final desktop = MediaQuery.sizeOf(context).width >= _desktopBreakpoint;

    final mainArea = Column(
      children: [
        _topHeader(desktop),
        Divider(height: 1, color: AppColors.border),
        Expanded(child: _mainContent()),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: desktop
          ? null
          : Drawer(
              width: 250,
              backgroundColor: AppColors.surface,
              child: SafeArea(child: _sidebar(inDrawer: true)),
            ),
      body: SafeArea(
        child: desktop
            ? Row(
                children: [
                  _sidebar(inDrawer: false),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                  ),
                  Expanded(child: mainArea),
                ],
              )
            : mainArea,
      ),
    );
  }
}
