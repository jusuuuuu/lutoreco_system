import 'package:flutter/foundation.dart';

import 'dish_data.dart';

/// The user's saved dishes (the heart button).
/// They are kept only while the app is open. Later, a groupmate can save and
/// load them from the backend in the two places marked "BACKEND" below.
class Favorites {
  Favorites._();

  /// Names of the saved dishes, in the order they were saved.
  static final ValueNotifier<List<String>> names = ValueNotifier<List<String>>(
    [],
  );

  /// The ingredients the user has right now. The dashboard keeps this
  /// updated, for compatibility with the dashboard.
  static List<String> ingredients = [];

  static bool isSaved(String dishName) => names.value.contains(dishName);

  static int get count => names.value.length;

  // BACKEND: save or remove this dish for the logged-in user
  static final Map<String, DishResult> _saved = {};

  static void toggle(String dishName, {DishResult? result}) {
    final list = List<String>.of(names.value);
    if (list.contains(dishName)) {
      list.remove(dishName);
      _saved.remove(dishName);
    } else {
      if (result == null) return;
      _saved[dishName] = result;
      list.add(dishName);
    }
    names.value = list; // a new list, so the screens refresh
  }

  // BACKEND: load the user's saved dishes after login
  static void clear() {
    _saved.clear();
    names.value = [];
  }

  /// The saved recipes retain their original ingredients and steps.
  static List<DishResult> results() => [
    for (final name in names.value)
      if (_saved.containsKey(name)) _saved[name]!,
  ];
}
