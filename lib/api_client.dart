import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'dish_data.dart';
import 'session_activity.dart';
import 'web_yolo_stub.dart'
    if (dart.library.js_interop) 'web_yolo_engine.dart'
    as web_yolo;

typedef JsonMap = Map<String, dynamic>;

class PickedPhoto {
  final Uint8List bytes;
  final String filename;

  const PickedPhoto({required this.bytes, required this.filename});
}

class ScanResult {
  final Map<String, double> ingredients;
  final List<int> historyIds;

  const ScanResult({required this.ingredients, required this.historyIds});
}

class AuthUser {
  final int userId;
  final String username;
  final String email;
  final String role;

  const AuthUser({
    required this.userId,
    required this.username,
    required this.email,
    this.role = 'user',
  });

  factory AuthUser.fromJson(JsonMap json) {
    return AuthUser(
      userId: json['user_id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
      role: (json['role'] as String?) ?? 'user',
    );
  }
}

class AdminRecipeItem {
  final int dishId;
  final String dishName;
  final String category;
  final String description;
  final int? servings;
  final String instructions;
  final String? imageUrl;
  final String mainIngredient;
  final List<String> ingredientsRaw;

  const AdminRecipeItem({
    required this.dishId,
    required this.dishName,
    required this.category,
    required this.description,
    this.servings,
    this.instructions = '',
    this.imageUrl,
    this.mainIngredient = '',
    this.ingredientsRaw = const [],
  });

  factory AdminRecipeItem.fromJson(JsonMap json) {
    return AdminRecipeItem(
      dishId: json['dish_id'] as int,
      dishName: json['dish_name'] as String,
      category: (json['category'] as String?) ?? 'Main dish',
      description: (json['description'] as String?) ?? '',
      servings: json['servings'] as int?,
      instructions: (json['instructions'] as String?) ?? '',
      imageUrl: json['image_url'] as String?,
      mainIngredient: (json['main_ingredient'] as String?) ?? '',
      ingredientsRaw:
          (json['ingredients_raw'] as List?)
              ?.map((v) => v.toString())
              .toList() ??
          const [],
    );
  }
}

class AdminIngredientItem {
  final int ingredientId;
  final String ingredientName;
  final String category;

  const AdminIngredientItem({
    required this.ingredientId,
    required this.ingredientName,
    required this.category,
  });

  factory AdminIngredientItem.fromJson(JsonMap json) {
    return AdminIngredientItem(
      ingredientId: json['ingredient_id'] as int,
      ingredientName: json['ingredient_name'] as String,
      category: (json['category'] as String?) ?? 'General',
    );
  }
}

class AdminUserItem {
  final int userId;
  final String username;
  final String email;
  final String role;
  final int scanCount;
  final bool isBanned;

  const AdminUserItem({
    required this.userId,
    required this.username,
    required this.email,
    required this.role,
    required this.scanCount,
    this.isBanned = false,
  });

  factory AdminUserItem.fromJson(JsonMap json) {
    return AdminUserItem(
      userId: json['user_id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
      role: (json['role'] as String?) ?? 'user',
      scanCount: (json['scan_count'] as num?)?.toInt() ?? 0,
      isBanned: json['is_banned'] == true,
    );
  }
}

class ApiClient {
  ApiClient._();

  static final sessionExpired = ValueNotifier<int>(0);

  static final sessionActivity = SessionActivity(
    onExpired: () {
      unawaited(logout());
      sessionExpired.value++;
    },
  );

  static Future<AuthUser?> restoreSession() async {
    final data = await sessionActivity.restore(baseUrl);

    if (data == null) return null;

    final user = AuthUser.fromJson(data['user'] as JsonMap);

    currentUser = user;

    _adminToken = user.role == 'admin' ? sessionActivity.token : null;

    _profileToken = user.role == 'user' ? sessionActivity.token : null;

    _preferredMeals = List<String>.from(data['preferred_meals'] ?? []);

    return user;
  }

  static AuthUser? currentUser;
  static String? _profileToken;
  static List<String> _preferredMeals = [];
  static List<String> get preferredMeals => List.unmodifiable(_preferredMeals);
  static final ValueNotifier<int> profileRevision = ValueNotifier<int>(0);

  static Future<void> updateUsername(String username, String currentPassword) =>
      _saveProfile('/api/profile/username', {
        'username': username,
        'current_password': currentPassword,
      });

  static Future<void> saveMealPreferences(List<String> meals) =>
      _saveProfile('/api/profile/preferences', {'meal_times': meals});

  static Future<void> _saveProfile(String path, JsonMap body) async {
    final token = _profileToken;
    final user = currentUser;
    if (token == null || user == null || user.role != 'user') {
      throw Exception('Please log in again.');
    }
    final response = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception(_extractError(response, 'Unable to save profile.'));
    }
    if (_profileToken != token || currentUser?.userId != user.userId) {
      throw Exception('Your session changed. Please log in again.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    currentUser = AuthUser.fromJson(data['user'] as JsonMap);
    _preferredMeals = List<String>.from(data['preferred_meals'] ?? []);
    profileRevision.value++;
  }

  static Future<List<JsonMap>> _savedActivityRequest(
    String method,
    String path,
  ) async {
    final token = _profileToken;
    final uid = currentUser?.userId;

    if (token == null || uid == null || currentUser?.role != 'user') {
      throw Exception('Please log in again.');
    }

    final client = http.Client();

    try {
      final request = http.Request(method, Uri.parse('$baseUrl$path'));

      request.headers['Authorization'] = 'Bearer $token';

      final response = await (() async => http.Response.fromStream(
        await client.send(request),
      ))().timeout(Duration(seconds: _cloudConnection ? 90 : 20));

      if (_profileToken != token || currentUser?.userId != uid) {
        throw Exception('Your session changed.');
      }

      if (response.statusCode != 200) {
        throw Exception(
          _extractError(response, 'Could not load saved activity.'),
        );
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;

      return data.map((item) => item as JsonMap).toList();
    } finally {
      client.close();
    }
  }

  static Future<List<DishResult>> getFavorites() async =>
      (await _savedActivityRequest(
        'GET',
        '/api/profile/favorites',
      )).map(DishResult.fromJson).toList();

  static Future<List<DishResult>> setFavorite(int id, bool save) async =>
      (await _savedActivityRequest(
        save ? 'PUT' : 'DELETE',
        '/api/profile/favorites/$id',
      )).map(DishResult.fromJson).toList();

  static Future<List<JsonMap>> getScanHistory() =>
      _savedActivityRequest('GET', '/api/profile/history');

  static Future<List<JsonMap>> hideScan(int id) =>
      _savedActivityRequest('DELETE', '/api/profile/history/$id');

  static String? _adminToken;

  static bool get _cloudConnection => Uri.tryParse(baseUrl)?.scheme == 'https';

  static String get baseUrl {
    const fromBuild = String.fromEnvironment('API_URL');
    if (fromBuild.isNotEmpty) return fromBuild;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  static String _extractError(http.Response response, String fallback) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map && data['detail'] != null) {
        return data['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  static Future<JsonMap> _passwordResetPost(String path, JsonMap body) async {
    final client = http.Client();

    try {
      final response = await client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: _cloudConnection ? 90 : 45));

      if (response.statusCode != 200) {
        String message = 'Unable to complete password recovery.';

        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));

          if (data is Map && data['detail'] is String) {
            message = data['detail'] as String;
          }
        } catch (_) {}

        throw Exception(message);
      }

      return jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    } on TimeoutException {
      throw Exception(
        'The server took too long to respond. '
        'Please try again.',
      );
    } on http.ClientException {
      throw Exception(
        'Could not connect to the server. '
        'Please check your connection.',
      );
    } finally {
      client.close();
    }
  }

  static Future<String> requestPasswordReset({required String email}) async {
    final data = await _passwordResetPost('/api/auth/password-reset/request', {
      'email': email.trim(),
    });

    final challenge = data['challenge_id'];

    if (challenge is! String || challenge.isEmpty) {
      throw Exception('Invalid server response.');
    }

    return challenge;
  }

  static Future<void> confirmPasswordReset({
    required String challengeId,
    required String otp,
    required String newPassword,
  }) async {
    final data = await _passwordResetPost('/api/auth/password-reset/confirm', {
      'challenge_id': challengeId,
      'otp': otp,
      'new_password': newPassword,
    });

    if (data['status'] != 'success') {
      throw Exception('Password reset was not completed.');
    }
  }

  static Future<String> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': username.trim(),
            'email': email.trim(),
            'password': password,
          }),
        )
        .timeout(Duration(seconds: _cloudConnection ? 90 : 45));
    if (response.statusCode != 200) {
      throw Exception(
        _extractError(response, 'Could not send verification code.'),
      );
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    return data['challenge_id'] as String;
  }

  static Future<void> verifyRegistration({
    required String challengeId,
    required String otp,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/register/verify'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'challenge_id': challengeId, 'otp': otp}),
        )
        .timeout(Duration(seconds: _cloudConnection ? 90 : 15));
    if (response.statusCode != 200) {
      throw Exception(_extractError(response, 'Verification failed.'));
    }
  }

  static Future<AuthUser> login({
    required String identifier,
    required String password,
    required String captchaToken,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'identifier': identifier.trim(),
            'password': password,
            'captcha_token': captchaToken,
            'idle_managed': true,
          }),
        )
        .timeout(Duration(seconds: _cloudConnection ? 90 : 15));

    if (response.statusCode != 200) {
      throw Exception(
        _extractError(response, 'Invalid username/email or password.'),
      );
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    final user = AuthUser.fromJson(data['user'] as JsonMap);
    currentUser = user;
    _adminToken = data['admin_token'] as String?;
    _profileToken = data['profile_token'] as String?;
    _preferredMeals = List<String>.from(data['preferred_meals'] ?? []);
    final sessionToken = _adminToken ?? _profileToken;

    if (sessionToken == null) {
      await logout();
      throw Exception('Authentication token missing.');
    }

    try {
      await sessionActivity.begin(
        baseUrl: baseUrl,
        token: sessionToken,
        role: user.role,
      );
    } catch (_) {
      await logout();
      rethrow;
    }

    return user;
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = currentUser;
    final token = _profileToken;

    if (user == null || token == null || user.role != 'user') {
      throw Exception('Please log in again.');
    }

    final http.Response response;

    try {
      response = await http
          .post(
            Uri.parse('$baseUrl/api/auth/change-password'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'user_id': user.userId,
              'current_password': currentPassword,
              'new_password': newPassword,
            }),
          )
          .timeout(Duration(seconds: _cloudConnection ? 90 : 15));
    } on TimeoutException {
      throw Exception(
        'Request timed out. Please try logging in to verify your password.',
      );
    } on http.ClientException {
      throw Exception('Cannot connect to the server.');
    }

    if (_profileToken != token || currentUser?.userId != user.userId) {
      throw Exception('Your session changed. Please log in again.');
    }

    if (response.statusCode != 200) {
      throw Exception(_extractError(response, 'Password change failed.'));
    }
  }

  static Future<void> logout() async {
    final token = _adminToken ?? _profileToken ?? sessionActivity.token;
    _adminToken = null;
    _profileToken = null;
    _preferredMeals = [];
    currentUser = null;
    if (token != null) {
      unawaited(_revokeAdminToken(token));
    }

    try {
      await sessionActivity.clear(baseUrl);
    } catch (_) {
      debugPrint('Unable to clear secure session storage.');
    }
  }

  static Future<void> _revokeAdminToken(String token) async {
    try {
      await http
          .post(
            Uri.parse('$baseUrl/api/auth/logout'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Local logout is complete even if the network is unavailable.
    }
  }

  static bool get usesNativeDetection =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const MethodChannel _nativeYolo = MethodChannel(
    'lutoreco/native_yolo',
  );

  static Future<List<List<JsonMap>>> _detectOnAndroid(
    List<PickedPhoto> photos,
  ) async {
    final all = <List<JsonMap>>[];
    for (final photo in photos) {
      final result = await _nativeYolo.invokeMapMethod<String, dynamic>(
        'detectImage',
        {'imageBytes': photo.bytes},
      );
      if (result == null ||
          result['success'] != true ||
          result['detections'] is! List) {
        throw StateError('Native ingredient detection failed.');
      }
      final best = <String, double>{};
      for (final item in result['detections'] as List) {
        final detection = item as Map;
        final name = detection['name'] as String;
        final confidence = (detection['confidence'] as num).toDouble();
        if (!confidence.isFinite || confidence <= 0.40 || confidence > 1) {
          continue;
        }
        if (confidence > (best[name] ?? 0.0)) {
          best[name] = confidence;
        }
      }
      all.add(
        best.entries
            .map(
              (e) => <String, dynamic>{
                'ingredient': e.key,
                'confidence': e.value,
              },
            )
            .toList(),
      );
    }
    return all;
  }

  static Future<dynamic> scanPhotos({
    required List<PickedPhoto> photos,
    int? userId,
  }) async {
    final result = await scanPhotosWithHistory(photos: photos, userId: userId);

    return result.ingredients;
  }

  static Future<ScanResult> scanPhotosWithHistory({
    required List<PickedPhoto> photos,
    int? userId,
  }) async {
    final user = currentUser;
    final token = _profileToken;
    if (user == null ||
        token == null ||
        user.role != 'user' ||
        (userId != null && userId != user.userId)) {
      throw Exception('Please log in again.');
    }
    final selected = List<PickedPhoto>.of(photos);
    if (selected.isEmpty || selected.length > 10) {
      throw Exception('Choose between 1 and 10 photos.');
    }
    if (selected.any(
      (p) => p.bytes.isEmpty || p.bytes.length > 25 * 1024 * 1024,
    )) {
      throw Exception('Each photo must be nonempty and at most 25 MB.');
    }

    final mobile = kIsWeb
        ? await web_yolo.detectWebPhotos(selected.map((photo) => photo.bytes))
        : usesNativeDetection
        ? await _detectOnAndroid(selected)
        : null;
    if (_profileToken != token || currentUser?.userId != user.userId) {
      throw Exception('Your session changed. Please log in again.');
    }
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/scan'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    if (mobile != null) {
      request.fields['mobile_detections'] = jsonEncode(mobile);
    }
    for (final photo in selected) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          photo.bytes,
          filename: photo.filename,
        ),
      );
    }
    final response = await (() async {
      final client = http.Client();
      try {
        return await http.Response.fromStream(await client.send(request));
      } finally {
        client.close();
      }
    })().timeout(const Duration(seconds: 90));
    if (response.statusCode != 200) {
      throw Exception(_extractError(response, 'Could not save scan.'));
    }
    if (_profileToken != token || currentUser?.userId != user.userId) {
      throw Exception('Your session changed. Please log in again.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    final list = data['ingredients'] as List<dynamic>? ?? [];
    final detected = <String, double>{};
    for (final item in list) {
      final map = item as JsonMap;
      detected[map['ingredient'].toString()] = (map['confidence'] as num)
          .toDouble();
    }
    final photoResults = data['photos'];

    if (photoResults is! List) {
      throw Exception('Missing scan history records.');
    }

    final historyIds = <int>[];

    for (final item in photoResults) {
      final map = item as JsonMap;
      final id = map['history_id'];

      if (id is! int || id <= 0) {
        throw Exception('Invalid scan history record.');
      }

      historyIds.add(id);
    }

    if (historyIds.length != selected.length ||
        historyIds.toSet().length != historyIds.length) {
      throw Exception('Incomplete scan history records.');
    }

    return ScanResult(
      ingredients: detected,
      historyIds: List<int>.unmodifiable(historyIds),
    );
  }

  static Future<List<DishResult>> recommend(
    List<String> ingredients, {
    List<int> historyIds = const [],
  }) async {
    final saveToHistory = historyIds.isNotEmpty;
    final token = _profileToken;

    if (saveToHistory && (token == null || currentUser?.role != 'user')) {
      throw Exception('Please log in again.');
    }

    final endpoint = saveToHistory
        ? '/api/scan/recommendations'
        : '/api/recommendations';

    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (saveToHistory) 'Authorization': 'Bearer $token',
    };

    final body = <String, dynamic>{
      'ingredients': ingredients,
      if (saveToHistory) 'history_ids': historyIds,
    };

    final response = await http
        .post(
          Uri.parse('$baseUrl$endpoint'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(Duration(seconds: _cloudConnection ? 90 : 15));

    if (response.statusCode != 200) {
      throw Exception('Server error (${response.statusCode})');
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    final results = data
        .map((item) => DishResult.fromJson(item as JsonMap))
        .toList();
    final preferred = _preferredMeals.map((m) => m.toLowerCase()).toSet();
    if (preferred.isEmpty) return results;
    bool matches(DishResult r) =>
        r.dish.mealTimes.any((m) => preferred.contains(m.toLowerCase()));
    // Preserve ingredient coverage as the primary ranking.
    // Apply food preferences only within the same coverage level.
    final levels = results.map((result) => result.matchedCount).toSet().toList()
      ..sort((a, b) => b.compareTo(a));

    return [
      for (final level in levels) ...[
        ...results.where((r) => r.matchedCount == level && matches(r)),
        ...results.where((r) => r.matchedCount == level && !matches(r)),
      ],
    ];
  }

  // ===================================================
  // ADMIN ENDPOINTS
  // ===================================================

  static Map<String, String> _adminHeaders() {
    final token = _adminToken;
    if (token == null) {
      throw Exception('Please log in as an administrator.');
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  static Future<dynamic> _adminRequest(
    String method,
    String path, {
    JsonMap? body,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers.addAll(_adminHeaders());
    if (body != null) request.body = jsonEncode(body);
    final response = await (() async {
      final client = http.Client();
      try {
        return await http.Response.fromStream(await client.send(request));
      } finally {
        client.close();
      }
    })().timeout(Duration(seconds: _cloudConnection ? 90 : 45));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_extractError(response, 'Admin request failed.'));
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  static Future<JsonMap> getAdminOverview() async =>
      (await _adminRequest('GET', '/api/admin/overview')) as JsonMap;

  static Future<List<AdminRecipeItem>> getAdminRecipes() async {
    final data = await _adminRequest('GET', '/api/admin/recipes') as List;
    return data.map((e) => AdminRecipeItem.fromJson(e as JsonMap)).toList();
  }

  static Future<void> createAdminRecipe({
    required String dishName,
    required String category,
    required String description,
    String? instructions,
    required String mainIngredient,
    required List<String> ingredientsRaw,
    Uint8List? imageBytes,
  }) async {
    await _adminRequest(
      'POST',
      '/api/admin/recipes',
      body: {
        'dish_name': dishName,
        'category': category,
        'description': description,
        'instructions': instructions,
        'main_ingredient': mainIngredient,
        'ingredients_raw': ingredientsRaw,
        if (imageBytes != null) 'image_base64': base64Encode(imageBytes),
      },
    );
  }

  static Future<void> updateAdminRecipe({
    required int dishId,
    required String dishName,
    required String category,
    required String description,
    String? instructions,
    required String mainIngredient,
    required List<String> ingredientsRaw,
    Uint8List? imageBytes,
  }) async {
    await _adminRequest(
      'PUT',
      '/api/admin/recipes/$dishId',
      body: {
        'dish_name': dishName,
        'category': category,
        'description': description,
        'instructions': instructions,
        'main_ingredient': mainIngredient,
        'ingredients_raw': ingredientsRaw,
        if (imageBytes != null) 'image_base64': base64Encode(imageBytes),
      },
    );
  }

  static Future<void> deleteAdminRecipe(int dishId) async {
    await _adminRequest('DELETE', '/api/admin/recipes/$dishId');
  }

  static Future<List<AdminUserItem>> getAdminUsers() async {
    final data = await _adminRequest('GET', '/api/admin/users') as List;
    return data.map((e) => AdminUserItem.fromJson(e as JsonMap)).toList();
  }

  static Future<JsonMap> getAdminReports() async =>
      (await _adminRequest('GET', '/api/admin/reports')) as JsonMap;

  static Future<void> setUserBanned(int userId, bool banned) async {
    await _adminRequest(
      'PATCH',
      '/api/admin/users/$userId/ban',
      body: {'banned': banned},
    );
  }

  static Future<void> deleteUser(int userId) async {
    await _adminRequest('DELETE', '/api/admin/users/$userId');
  }

  static Future<String> requestAdminPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final data = await _adminRequest(
      'POST',
      '/api/admin/password/request',
      body: {'current_password': currentPassword, 'new_password': newPassword},
    ) as JsonMap;
    return data['challenge_id'] as String;
  }

  static Future<void> verifyAdminPassword({
    required String challengeId,
    required String otp,
  }) async {
    await _adminRequest(
      'POST',
      '/api/admin/password/verify',
      body: {'challenge_id': challengeId, 'otp': otp},
    );
  }
}
