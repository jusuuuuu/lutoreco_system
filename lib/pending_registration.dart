import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';

class PendingRegistration {
  const PendingRegistration({
    required this.challengeId,
    required this.username,
    required this.email,
    required this.retryAt,
    required this.expiresAt,
    this.codeSent = false,
  });

  final String challengeId;
  final String username;
  final String email;
  final DateTime retryAt;
  final DateTime expiresAt;
  final bool codeSent;

  static bool get enabled =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _storage = FlutterSecureStorage();
  static String get _key =>
      'lutoreco_registration_v1_${base64Url.encode(utf8.encode(ApiClient.baseUrl))}';

  static String _validatedId(Object? value) {
    if (value is! String || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(value)) {
      throw const FormatException('Invalid registration challenge.');
    }
    return value;
  }

  Map<String, dynamic> toJson() => {
    'challenge_id': challengeId,
    'username': username,
    'email': email,
    'retry_at': retryAt.toUtc().toIso8601String(),
    'expires_at': expiresAt.toUtc().toIso8601String(),
  };

  factory PendingRegistration.fromJson(Map<String, dynamic> data) =>
      PendingRegistration(
        challengeId: _validatedId(data['challenge_id']),
        username: data['username'] as String,
        email: data['email'] as String,
        retryAt: DateTime.parse(data['retry_at'] as String).toUtc(),
        expiresAt: DateTime.parse(data['expires_at'] as String).toUtc(),
      );

  factory PendingRegistration.fromResponse(
    Map<String, dynamic> data, {
    required String username,
    required String email,
    DateTime? now,
  }) {
    final clock = (now ?? DateTime.now()).toUtc();
    if (data['status'] != 'otp_required') {
      throw const FormatException('Invalid registration response.');
    }
    final retry = data['retry_after'];
    final expires = data['expires_in'];
    if (retry is! int ||
        retry < 0 ||
        retry > 3600 ||
        expires is! int ||
        expires < 0 ||
        expires > 300) {
      throw const FormatException('Invalid registration timing.');
    }
    return PendingRegistration(
      challengeId: _validatedId(data['challenge_id']),
      username: username.trim(),
      email: email.trim().toLowerCase(),
      retryAt: clock.add(Duration(seconds: retry)),
      expiresAt: clock.add(Duration(seconds: expires)),
      codeSent: data['code_sent'] == true,
    );
  }

  static Future<PendingRegistration?> load() async {
    if (!enabled) return null;
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return null;
      return PendingRegistration.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      debugPrint('Unable to restore pending registration.');
      return null;
    }
  }

  Future<void> save() async {
    if (enabled) await _storage.write(key: _key, value: jsonEncode(toJson()));
  }

  static Future<void> clear() async {
    if (!enabled) return;
    try {
      await _storage.delete(key: _key);
    } catch (_) {
      await _storage.write(key: _key, value: '');
    }
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final client = http.Client();
    try {
      final response = await client
          .post(
            Uri.parse('${ApiClient.baseUrl}$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(
            Duration(
              seconds: ApiClient.baseUrl.startsWith('https://') ? 90 : 45,
            ),
          );
      Object? data;
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw Exception('Unable to contact verification service. Try again.');
      }
      if (response.statusCode != 200 || data is! Map<String, dynamic>) {
        throw Exception(
          data is Map && data['detail'] is String
              ? data['detail']
              : 'Unable to request verification. Try again.',
        );
      }
      return data;
    } finally {
      client.close();
    }
  }

  static Future<PendingRegistration> request({
    required String username,
    required String email,
    required String password,
  }) async {
    final data = await _post('/api/auth/register', {
      'username': username.trim(),
      'email': email.trim(),
      'password': password,
      'resume_pending': true,
    });
    return PendingRegistration.fromResponse(
      data,
      username: username,
      email: email,
    );
  }

  Future<PendingRegistration> resend() async {
    final data = await _post('/api/auth/register/resend', {
      'challenge_id': challengeId,
    });
    return PendingRegistration.fromResponse(
      data,
      username: username,
      email: email,
    );
  }
}
