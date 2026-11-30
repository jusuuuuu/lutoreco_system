import 'app_navigation.dart';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'saved_activity_status.dart';
import 'results_page.dart';
import 'scan_history.dart';

class HistoryPage extends StatelessWidget {
  /// Called by the "Scan ingredients" button on the empty screen.
  final VoidCallback onGoHome;

  const HistoryPage({super.key, required this.onGoHome});

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.14)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }

  Widget _scanCard(BuildContext context, ScanRecord record) {
    final bestName = record.bestDishName;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.when,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.text,
                          ),
                        ),
                        Text(
                          '${record.ingredients.length} ingredient${record.ingredients.length == 1 ? '' : 's'}',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove from history',
                    icon: Icon(Icons.delete_outline, color: AppColors.textSoft),
                    onPressed: ScanHistory.store.busy
                        ? null
                        : () async {
                            try {
                              await ScanHistory.remove(record);
                            } catch (_) {
                              if (!context.mounted) return;

                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not remove scan. Please retry.',
                                  ),
                                ),
                              );
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [for (final item in record.ingredients) _chip(item)],
              ),
              if (bestName != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.restaurant_menu,
                      size: 18,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Suggested dish: $bestName',
                        style: TextStyle(fontSize: 14, color: AppColors.text),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.chip,
                    foregroundColor: AppColors.text,
                    side: BorderSide(color: AppColors.border),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: record.ingredients.isEmpty
                      ? null
                      : () {
                          AppNavigation.push<void>(
                            context,
                            'history-recommendations',
                            (settings) => MaterialPageRoute<void>(
                              settings: settings,
                              builder: (context) => ResultsPage(
                                ingredients: List.of(record.ingredients),
                              ),
                            ),
                          );
                        },
                  child: const Text('See dishes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(
                Icons.history_rounded,
                size: 38,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'No scans yet',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Balik-kusina.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 16,
                fontFamily: 'Georgia',
                fontFamilyFallback: const ['Noto Serif', 'serif'],
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your past scans will show up here. Try your first one!',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSoft),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 220,
              child: ElevatedButton(
                onPressed: onGoHome,
                child: const Text('Scan ingredients'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ValueListenableBuilder<List<ScanRecord>>(
      valueListenable: ScanHistory.records,
      builder: (context, scans, _) {
        if (!ScanHistory.store.ready || ScanHistory.store.failed) {
          return SavedActivityStatus(
            failed: ScanHistory.store.failed && !ScanHistory.store.busy,
            onRetry: () {
              ScanHistory.refresh();
            },
          );
        }

        if (scans.isEmpty) return _emptyState();

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'History',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Balik-kusina.',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 16,
                    fontFamily: 'Georgia',
                    fontFamilyFallback: const ['Noto Serif', 'serif'],
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your past scans',
                  style: TextStyle(color: AppColors.textSoft),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < scans.length; i++)
                  _scanCard(context, scans[i]),
              ],
            ),
          ),
        );
      },
    );
  }
}
