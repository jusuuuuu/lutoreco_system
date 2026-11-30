import 'api_client.dart';
import 'saved_activity_store.dart';

class ScanRecord {
  final int id;
  final String when;
  final List<String> ingredients;
  final String? bestDishName;
  final double? bestScore;

  const ScanRecord({
    required this.id,
    required this.when,
    required this.ingredients,
    this.bestDishName,
    this.bestScore,
  });

  factory ScanRecord.fromJson(Map<String, dynamic> json) {
    final time = DateTime.tryParse(json['created_at']?.toString() ?? '')
        ?.toLocal();

    final date = time == null
        ? 'Date unavailable'
        : '${time.year}-${time.month.toString().padLeft(2, '0')}-'
              '${time.day.toString().padLeft(2, '0')} '
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return ScanRecord(
      id: json['history_id'] as int,
      when: date,
      ingredients: List<String>.from(json['ingredients'] as List),
      bestDishName: json['best_dish_name'] as String?,
      bestScore: (json['best_score'] as num?)?.toDouble(),
    );
  }
}

class ScanHistory {
  ScanHistory._();

  static final store = SavedActivityStore<ScanRecord>();
  static final records = store.items;

  static Future<void> refresh() => store.refresh(
    () async =>
        (await ApiClient.getScanHistory()).map(ScanRecord.fromJson).toList(),
  );

  static Future<void> remove(ScanRecord record) => store.change(
    () async =>
        (await ApiClient.hideScan(record.id)).map(ScanRecord.fromJson).toList(),
  );

  static void clear() => store.clear();
}
