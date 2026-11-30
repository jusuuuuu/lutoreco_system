import 'package:flutter/material.dart';

import 'api_client.dart';
import 'app_theme.dart';
import 'dish_card.dart';
import 'dish_data.dart';
import 'dish_skeleton.dart';
import 'photo_background.dart';

class ResultsPage extends StatefulWidget {
  final List<String> ingredients;

  const ResultsPage({super.key, required this.ingredients});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  List<DishResult> _allResults = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  Future<void> _loadResults() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await ApiClient.recommend(widget.ingredients);
      if (!mounted) return;
      setState(() {
        _allResults = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allResults = [];
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Recommended dishes')),
      body: PhotoBackground(
        imagePath: AppImages.dashboardBackground,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Anong ulam natin ngayon?',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 20,
                      fontFamily: 'Georgia',
                      fontFamilyFallback: const ['Noto Serif', 'serif'],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your ingredients',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in widget.ingredients)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.chip,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const DishSkeletonGrid(count: 6)
                  else if (_failed)
                    Column(
                      children: [
                        const Text(
                          'Could not load recipes. Check your connection.',
                        ),
                        TextButton(
                          onPressed: _loadResults,
                          child: const Text('Retry'),
                        ),
                      ],
                    )
                  else ...[
                    Text(
                      'Showing ${_allResults.length} dishes',
                      style: TextStyle(fontSize: 13, color: AppColors.textSoft),
                    ),
                    const SizedBox(height: 10),
                    if (_allResults.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          'No recommended dishes found.',
                          style: TextStyle(color: AppColors.textSoft),
                        ),
                      )
                    else
                      DishGrid(results: _allResults),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
