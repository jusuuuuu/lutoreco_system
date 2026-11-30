import 'package:flutter_test/flutter_test.dart';
import 'package:lutoreco_system/pending_registration.dart';

void main() {
  final id = List.filled(43, 'a').join();
  final now = DateTime.utc(2026, 11, 30);

  test('registration persistence keeps challenge and absolute deadlines', () {
    final value = PendingRegistration.fromResponse(
      {
        'status': 'otp_required',
        'challenge_id': id,
        'retry_after': 60,
        'expires_in': 300,
        'code_sent': true,
      },
      username: 'sampleuser',
      email: 'SAMPLE@example.com',
      now: now,
    );
    final restored = PendingRegistration.fromJson(value.toJson());
    expect(restored.challengeId, id);
    expect(restored.email, 'sample@example.com');
    expect(restored.retryAt, now.add(const Duration(seconds: 60)));
    expect(restored.expiresAt, now.add(const Duration(minutes: 5)));
    expect(restored.codeSent, isFalse);
    expect(value.toJson().keys.toSet(), {
      'challenge_id',
      'username',
      'email',
      'retry_at',
      'expires_at',
    });
  });

  test('expired registration can retain server-enforced retry deadline', () {
    final value = PendingRegistration.fromResponse(
      {
        'status': 'otp_required',
        'challenge_id': id,
        'retry_after': 1800,
        'expires_in': 0,
        'code_sent': false,
      },
      username: 'sampleuser',
      email: 'sample@example.com',
      now: now,
    );
    expect(value.expiresAt, now);
    expect(value.retryAt, now.add(const Duration(minutes: 30)));
    expect(value.codeSent, isFalse);
  });
}
