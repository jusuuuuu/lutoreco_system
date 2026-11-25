import 'package:flutter/foundation.dart';

class ScanRecord {
  final String when;
  final List<String> ingredients;
  final String? bestDishName;
  final double? bestScore;

  const ScanRecord({
    required this.when,
    required this.ingredients,
    this.bestDishName,
    this.bestScore,
  });
}

class ScanHistory {
  ScanHistory._();

  // Starts empty for every newly registered or logged-in user
  static final ValueNotifier<List<ScanRecord>> records =
      ValueNotifier<List<ScanRecord>>([]);

  static String _formatNow() {
    final now = DateTime.now();
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.hour >= 12 ? 'PM' : 'AM';
    return 'Today, $hour12:$minute $period';
  }

  static void add({
    required List<String> ingredients,
    String? bestDishName,
    double? bestScore,
  }) {
    if (ingredients.isEmpty) return;

    final updated = [
      ScanRecord(
        when: _formatNow(),
        ingredients: List<String>.unmodifiable(ingredients),
        bestDishName: bestDishName,
        bestScore: bestScore,
      ),
      ...records.value,
    ];
    records.value = updated;
  }

  static void removeAt(int index) {
    final updated = List<ScanRecord>.of(records.value)..removeAt(index);
    records.value = updated;
  }

  static void clear() {
    records.value = [];
  }
}
