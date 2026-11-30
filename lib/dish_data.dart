import 'package:flutter/material.dart';

class Dish {
  final String name;
  final IconData icon;
  final List<String> ingredients;
  final List<String> ingredientsRaw;

  // Photo file in the app (optional). If it is null or the file is missing,
  // the card shows the icon instead.
  final String? image;

  // New fields that come from the backend
  final int? id;
  final String? description;
  final String? category;
  final List<String> mealTimes;
  final List<String> steps;

  const Dish(
    this.name,
    this.icon,
    this.ingredients, {
    this.image,
    this.id,
    this.description,
    this.category,
    this.mealTimes = const [],
    this.steps = const [],
    this.ingredientsRaw = const [],
  });

  // Builds a Dish from the backend's JSON ("dish" part of the response)
  factory Dish.fromJson(Map<String, dynamic> json) {
    return Dish(
      json['name'] as String,
      Icons.restaurant, // the backend has no icon, so use a default
      List<String>.from(json['ingredients'] ?? []),
      image: json['image_url'] as String?,
      id: json['id'] as int?,
      description: json['description'] as String?,
      category: json['category'] as String?,
      mealTimes: List<String>.from(json['meal_times'] ?? []),
      steps: List<String>.from(json['steps'] ?? []),
      ingredientsRaw: List<String>.from(json['ingredients_raw'] ?? []),
    );
  }
}

class DishResult {
  final Dish dish;
  final double score;
  final List<String> missing;

  final int matchedCount;

  DishResult(this.dish, this.score, this.missing, {this.matchedCount = 0});

  // Builds a DishResult from one item of the backend's list
  factory DishResult.fromJson(Map<String, dynamic> json) {
    return DishResult(
      Dish.fromJson(json['dish'] as Map<String, dynamic>),
      (json['score'] as num).toDouble(),
      List<String>.from(json['missing'] ?? []),
      matchedCount: (json['matched_count'] as num?)?.toInt() ?? 0,
    );
  }
}

// Sample dishes (later, these come from the database)
// Photos go in assets/images/dishes/ (see the image: line of each dish).
const List<Dish> sampleDishes = [
  Dish('Pork Sinigang', Icons.soup_kitchen, [
    'pork',
    'tamarind',
    'tomato',
    'onion',
    'radish',
  ], image: 'assets/images/dishes/pork_sinigang.jpg'),
  Dish('Pork Adobo', Icons.rice_bowl, [
    'pork',
    'soy sauce',
    'vinegar',
    'garlic',
    'pepper',
  ], image: 'assets/images/dishes/pork_adobo.jpg'),
  Dish('Pork Menudo', Icons.local_fire_department, [
    'pork',
    'tomato',
    'garlic',
    'onion',
    'potato',
    'carrot',
  ], image: 'assets/images/dishes/pork_menudo.jpg'),
  Dish('Tinolang Manok', Icons.ramen_dining, [
    'chicken',
    'ginger',
    'garlic',
    'onion',
    'papaya',
  ], image: 'assets/images/dishes/tinolang_manok.jpg'),
  Dish('Chicken Adobo', Icons.rice_bowl, [
    'chicken',
    'soy sauce',
    'vinegar',
    'garlic',
    'pepper',
  ], image: 'assets/images/dishes/chicken_adobo.jpg'),
  Dish('Ginisang Munggo', Icons.set_meal, [
    'mung beans',
    'garlic',
    'onion',
    'tomato',
    'pork',
  ], image: 'assets/images/dishes/ginisang_munggo.jpg'),
];

// Checks your ingredients against each dish, best match first
List<DishResult> recommendDishes(List<String> ingredients) {
  final have = ingredients.map((e) => e.toLowerCase().trim()).toList();
  final results = <DishResult>[];

  for (final dish in sampleDishes) {
    final missing = dish.ingredients.where((i) => !have.contains(i)).toList();
    final matched = dish.ingredients.length - missing.length;

    if (matched == 0) continue;

    results.add(DishResult(dish, matched / dish.ingredients.length, missing));
  }

  results.sort((a, b) => b.score.compareTo(a.score));
  return results;
}

// Note: the match color (green / brown-gold / soft brown) now lives in
// app_theme.dart as matchColor(score), so all colors stay in one place.
