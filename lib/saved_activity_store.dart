import 'package:flutter/foundation.dart';

class SavedActivityStore<T> {
  final items = ValueNotifier<List<T>>([]);

  int _generation = 0;
  int _pending = 0;

  Future<void> _tail = Future<void>.value();

  bool ready = false;
  bool failed = false;

  bool get busy => _pending > 0;

  void _notify() {
    items.value = List<T>.unmodifiable(items.value);
  }

  Future<void> _run(Future<List<T>> Function() request) {
    final generation = _generation;
    _pending++;

    final task = _tail.then<void>((_) async {
      if (generation != _generation) return;

      try {
        final data = await request();

        if (generation != _generation) return;

        ready = true;
        failed = false;

        items.value = List<T>.unmodifiable(data);
      } catch (_) {
        if (generation != _generation) return;

        failed = true;
        rethrow;
      } finally {
        if (generation == _generation) {
          _pending--;
          _notify();
        }
      }
    });

    _tail = task.then<void>((_) {}, onError: (Object e, StackTrace s) {});

    _notify();

    return task;
  }

  Future<void> refresh(Future<List<T>> Function() request) async {
    try {
      await _run(request);
    } catch (_) {
      // The view displays a retry state.
    }
  }

  Future<void> change(Future<List<T>> Function() request) {
    if (busy || !ready || failed) {
      return Future<void>.error(Exception('Refresh saved activity first.'));
    }

    return _run(request);
  }

  void clear() {
    _generation++;
    _pending = 0;
    _tail = Future<void>.value();

    ready = false;
    failed = false;

    items.value = <T>[];
  }
}
