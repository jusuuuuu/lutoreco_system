import 'app_navigation.dart';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'app_theme.dart';
import 'profile_tools.dart';
import 'change_password_page.dart';
import 'favorites.dart';
import 'dish_data.dart';
import 'favorites_page.dart';
import 'luto_logo.dart';
import 'scan_history.dart';

class ProfilePage extends StatelessWidget {
  final VoidCallback onLogout;

  const ProfilePage({super.key, required this.onLogout});

  String get _name => ApiClient.currentUser?.username ?? 'Not signed in';
  String get _email => ApiClient.currentUser?.email ?? 'Please log in again';

  void _openSaved(BuildContext context) {
    Favorites.refresh();
    AppNavigation.push<void>(
      context,
      'favorites',
      (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const FavoritesPage(),
      ),
    );
  }

  Future<void> _openChangePassword(BuildContext context) async {
    if (ApiClient.currentUser == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please log in again.')));
      return;
    }

    final changed = await AppNavigation.push<bool>(
      context,
      'change-password',
      (settings) => MaterialPageRoute<bool>(
        settings: settings,
        builder: (_) => const ChangePasswordPage(),
      ),
    );

    if (!context.mounted || changed != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Password changed successfully.')),
    );
  }

  Widget _stat(String number, String label, {VoidCallback? onTap}) {
    return Expanded(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Text(
                  number,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(fontSize: 13, color: AppColors.textSoft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(text, style: TextStyle(color: AppColors.text)),
      trailing: Icon(Icons.chevron_right, color: AppColors.textSoft),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppColors.primary,
                      child: Icon(
                        Icons.person,
                        size: 32,
                        color: AppColors.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _email,
                            style: TextStyle(color: AppColors.textSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ValueListenableBuilder<List<ScanRecord>>(
                  valueListenable: ScanHistory.records,
                  builder: (context, scans, _) => _stat(
                    ScanHistory.store.ready && !ScanHistory.store.failed
                        ? '${scans.length}'
                        : '—',
                    'Scans',
                  ),
                ),
                const SizedBox(width: 12),
                ValueListenableBuilder<List<DishResult>>(
                  valueListenable: Favorites.items,
                  builder: (context, dishes, _) => _stat(
                    Favorites.store.ready && !Favorites.store.failed
                        ? '${dishes.length}'
                        : '—',
                    'Saved dishes',
                    onTap: () => _openSaved(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  _row(
                    Icons.favorite_border,
                    'Saved dishes',
                    () => _openSaved(context),
                  ),
                  const Divider(height: 1),
                  _row(
                    Icons.edit_outlined,
                    'Edit profile',
                    () => showEditProfile(context),
                  ),
                  const Divider(height: 1),
                  _row(
                    Icons.lock_outline,
                    'Change password',
                    () => _openChangePassword(context),
                  ),
                  const Divider(height: 1),
                  _row(
                    Icons.restaurant_outlined,
                    'Food preferences',
                    () => showFoodPreferences(context),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: Icon(
                      Icons.dark_mode_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Dark mode',
                      style: TextStyle(color: AppColors.text),
                    ),
                    value: AppColors.isDark,
                    onChanged: (value) => AppColors.setDark(value),
                  ),
                  const Divider(height: 1),
                  _row(Icons.info_outline, 'About LutoReco', () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'LutoReco',
                      applicationVersion: '1.0.0',
                      applicationIcon: const LutoLogo(size: 40),
                      children: const [
                        SizedBox(height: 8),
                        Text('Cook with what you have.'),
                      ],
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}
