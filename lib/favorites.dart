import 'api_client.dart';
import 'dish_data.dart';
import 'saved_activity_store.dart';

class Favorites {
  Favorites._();

  static final store = SavedActivityStore<DishResult>();
  static final items = store.items;

  static bool isSaved(int? id) =>
      id != null && items.value.any((result) => result.dish.id == id);

  static Future<void> refresh() => store.refresh(ApiClient.getFavorites);

  static Future<void> toggle(DishResult result) async {
    final id = result.dish.id;

    if (id == null) {
      throw Exception('This dish is unavailable.');
    }

    await store.change(() => ApiClient.setFavorite(id, !isSaved(id)));
  }

  static void clear() => store.clear();
}
