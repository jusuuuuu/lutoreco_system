import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class SessionRejected implements Exception {}

class SessionStamp {
  static const idleTimeout = Duration(hours: 1);

  final String token;
  final String role;
  final DateTime lastActivity;

  const SessionStamp({
    required this.token,
    required this.role,
    required this.lastActivity,
  });

  bool isExpired(DateTime now) {
    return now.isBefore(lastActivity) ||
        now.difference(lastActivity) >= idleTimeout;
  }

  SessionStamp touch(DateTime now) =>
      SessionStamp(token: token, role: role, lastActivity: now);

  Map<String, dynamic> toJson() => {
    'token': token,
    'role': role,
    'last_activity': lastActivity.toIso8601String(),
  };

  factory SessionStamp.fromJson(Map<String, dynamic> json) {
    final token = json['token'] as String;
    final role = json['role'] as String;

    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(token) ||
        !['user', 'admin'].contains(role)) {
      throw const FormatException('Invalid stored session.');
    }

    return SessionStamp(
      token: token,
      role: role,
      lastActivity: DateTime.parse(json['last_activity'] as String).toUtc(),
    );
  }
}

typedef ResumeRequest = Future<Map<String, dynamic>> Function(
  String baseUrl,
  String token,
  String role,
);

class SessionActivity {
  final VoidCallback onExpired;

  final DateTime Function() _clock;
  final ResumeRequest _resumeRequest;
  final bool? storeOnDevice;

  SessionActivity({
    required this.onExpired,
    DateTime Function()? clock,
    ResumeRequest? resumeRequest,
    this.storeOnDevice,
  }) : _clock = clock ?? DateTime.now,
       _resumeRequest = resumeRequest ?? _requestResume;

  static const _storage = FlutterSecureStorage(
    webOptions: WebOptions(useSessionStorage: true),
  );

  static const _renewInterval = Duration(seconds: 15);

  SessionStamp? _stamp;

  String? _baseUrl;
  String? _pendingToken;

  DateTime? _lastAttempt;

  Timer? _idleTimer;
  Timer? _renewTimer;

  bool _foreground = true;
  bool _renewing = false;

  int _generation = 0;

  Future<void>? _storageQueue;

  bool get _persistent =>
      storeOnDevice ??
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android);

  String? get token => _stamp?.token ?? _pendingToken;

  DateTime get _now => _clock().toUtc();

  String _key(String baseUrl) {
    return 'lutoreco_session_v1_'
        '${base64Url.encode(utf8.encode(baseUrl))}';
  }

  Future<void> _queueStorage(Future<void> Function() operation) {
    final previous = _storageQueue;

    final task = previous == null
        ? Future<void>.sync(operation)
        : previous.then<void>((_) => operation());

    late final Future<void> tail;

    void releaseQueue() {
      if (identical(_storageQueue, tail)) {
        _storageQueue = null;
      }
    }

    tail = task.then<void>(
      (_) => releaseQueue(),
      onError: (Object error, StackTrace stack) {
        releaseQueue();
      },
    );

    _storageQueue = tail;

    return task;
  }

  Future<void> _save(SessionStamp stamp) async {
    final base = _baseUrl;

    if (!_persistent || base == null) return;

    final key = _key(base);
    final value = jsonEncode(stamp.toJson());

    await _queueStorage(() => _storage.write(key: key, value: value));
  }

  void _saveActivity(SessionStamp stamp) {
    unawaited(
      _save(stamp).catchError((Object error) {
        debugPrint('Unable to persist session activity.');
      }),
    );
  }

  void _resetRuntime() {
    _generation++;

    _idleTimer?.cancel();
    _renewTimer?.cancel();

    _idleTimer = null;
    _renewTimer = null;

    _stamp = null;
    _pendingToken = null;
    _baseUrl = null;
    _lastAttempt = null;
    _renewing = false;
  }

  Future<void> begin({
    required String baseUrl,
    required String token,
    required String role,
  }) async {
    _resetRuntime();

    final generation = _generation;
    final now = _now;

    _baseUrl = baseUrl;
    _lastAttempt = now;

    final stamp = SessionStamp(token: token, role: role, lastActivity: now);

    _stamp = stamp;

    try {
      await _save(stamp);

      if (generation != _generation) return;

      _armIdleTimer();
    } catch (_) {
      if (generation == _generation) {
        _resetRuntime();
      }

      throw Exception('Unable to securely save the session.');
    }
  }

  Future<Map<String, dynamic>?> restore(String baseUrl) async {
    if (!_persistent) return null;

    final pending = _storageQueue;

    if (pending != null) {
      await pending;
    }

    final value = await _storage.read(key: _key(baseUrl));

    if (value == null || value.isEmpty) {
      return null;
    }

    final SessionStamp saved;

    try {
      saved = SessionStamp.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      await clear(baseUrl);
      return null;
    }

    if (saved.isExpired(_now)) {
      await clear(baseUrl);
      return null;
    }

    _pendingToken = saved.token;

    try {
      final data = await _resumeRequest(baseUrl, saved.token, saved.role);

      await begin(baseUrl: baseUrl, token: saved.token, role: saved.role);

      return data;
    } on SessionRejected {
      await clear(baseUrl);
      return null;
    }
  }

  void activity() {
    final stamp = _stamp;

    if (stamp == null || !_foreground) return;

    final now = _now;

    if (stamp.isExpired(now)) {
      _expire();
      return;
    }

    final updated = stamp.touch(now);

    _stamp = updated;

    _saveActivity(updated);
    _armIdleTimer();
    _scheduleRenewal();
  }

  void setForeground(bool foreground) {
    if (_foreground == foreground) return;

    _foreground = foreground;

    if (!foreground) {
      _renewTimer?.cancel();
      _renewTimer = null;

      final stamp = _stamp;

      if (stamp != null) {
        _saveActivity(stamp);
      }

      return;
    }

    if (_stamp != null) {
      // Returning to the foreground is user activity,
      // but must never restore an expired session.
      _lastAttempt = null;
      activity();
    }
  }

  void _armIdleTimer() {
    _idleTimer?.cancel();

    final stamp = _stamp;

    if (stamp == null) return;

    final now = _now;

    if (stamp.isExpired(now)) {
      _expire();
      return;
    }

    final remaining =
        SessionStamp.idleTimeout - now.difference(stamp.lastActivity);

    _idleTimer = Timer(remaining, () {
      final current = _stamp;

      if (current == null) return;

      if (current.isExpired(_now)) {
        _expire();
      } else {
        _armIdleTimer();
      }
    });
  }

  void _scheduleRenewal() {
    final stamp = _stamp;

    if (stamp == null || !_foreground || _renewing) {
      return;
    }

    final lastAttempt = _lastAttempt;

    if (lastAttempt != null && !stamp.lastActivity.isAfter(lastAttempt)) {
      return;
    }

    _renewTimer?.cancel();

    final elapsed = lastAttempt == null
        ? _renewInterval
        : _now.difference(lastAttempt);

    if (elapsed >= _renewInterval) {
      unawaited(_renew());
    } else {
      _renewTimer = Timer(_renewInterval - elapsed, () => unawaited(_renew()));
    }
  }

  Future<void> _renew() async {
    final stamp = _stamp;
    final base = _baseUrl;

    if (stamp == null || base == null || !_foreground || _renewing) {
      return;
    }

    if (stamp.isExpired(_now)) {
      _expire();
      return;
    }

    final generation = _generation;

    _renewing = true;
    _lastAttempt = _now;

    try {
      await _resumeRequest(base, stamp.token, stamp.role);
    } on SessionRejected {
      if (generation == _generation) {
        _expire();
      }
    } catch (_) {
      // A temporary network failure is not equivalent
      // to an expired or revoked session.
    } finally {
      if (generation == _generation) {
        _renewing = false;
        _scheduleRenewal();
      }
    }
  }

  void _expire() {
    if (_stamp == null) return;

    _resetRuntime();
    onExpired();
  }

  Future<void> clear(String baseUrl) async {
    _resetRuntime();

    if (!_persistent) return;

    final key = _key(baseUrl);

    await _queueStorage(() async {
      try {
        await _storage.delete(key: key);
      } catch (_) {
        // If deletion fails, try replacing the saved
        // session with an empty value.
        await _storage.write(key: key, value: '');
      }
    });
  }

  static Future<Map<String, dynamic>> _requestResume(
    String baseUrl,
    String token,
    String role,
  ) async {
    final client = http.Client();

    try {
      final cloud = Uri.tryParse(baseUrl)?.scheme == 'https';

      final response = await client
          .post(
            Uri.parse('$baseUrl/api/auth/session/resume'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'role': role}),
          )
          .timeout(Duration(seconds: cloud ? 90 : 15));

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw SessionRejected();
      }

      if (response.statusCode != 200) {
        throw Exception('Unable to verify your session.');
      }

      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      final user = data['user'];

      if (data['status'] != 'success' || user is! Map || user['role'] != role) {
        throw Exception('Invalid session response.');
      }

      return data;
    } finally {
      client.close();
    }
  }
}
