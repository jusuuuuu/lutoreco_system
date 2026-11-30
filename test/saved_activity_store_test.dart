import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/saved_activity_store.dart';
import 'package:lutoreco_system/scan_history.dart';

void main() {
  test('loads and changes saved records', () async {
    final store = SavedActivityStore<int>();

    await store.refresh(() async => [1]);

    expect(store.ready, isTrue);

    await store.change(() async => [1, 2]);

    expect(store.items.value, [1, 2]);
    expect(store.busy, isFalse);
  });

  test('failed load supports retry', () async {
    final store = SavedActivityStore<int>();

    await store.refresh(() async => throw Exception('offline'));

    expect(store.failed, isTrue);

    await store.refresh(() async => [3]);

    expect(store.failed, isFalse);
    expect(store.items.value, [3]);
  });

  test('old account response cannot restore data after clear', () async {
    final store = SavedActivityStore<int>();

    final old = Completer<List<int>>();
    final started = Completer<void>();

    final loading = store.refresh(() {
      started.complete();
      return old.future;
    });

    await started.future;

    store.clear();

    await store.refresh(() async => [2]);

    old.complete([1]);

    await loading;

    expect(store.items.value, [2]);
    expect(store.busy, isFalse);
  });

  test('history parses stable ID and missing timestamp', () {
    final record = ScanRecord.fromJson({
      'history_id': 91,
      'created_at': null,
      'ingredients': ['chicken'],
      'best_dish_name': null,
      'best_score': null,
    });

    expect(record.id, 91);
    expect(record.when, 'Date unavailable');
    expect(record.ingredients, ['chicken']);
  });
}
