import 'package:flutter_test/flutter_test.dart';

import 'package:lutoreco_system/session_activity.dart';

void main() {
  const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  final initial = DateTime.utc(2026, 11, 28, 10);

  test('session remains valid until one hour', () {
    final stamp = SessionStamp(
      token: token,
      role: 'user',
      lastActivity: initial,
    );

    expect(
      stamp.isExpired(initial.add(const Duration(minutes: 59, seconds: 59))),
      isFalse,
    );

    expect(stamp.isExpired(initial.add(const Duration(hours: 1))), isTrue);
  });

  test('saved session retains its identity and timestamp', () {
    final original = SessionStamp(
      token: token,
      role: 'admin',
      lastActivity: initial,
    );

    final restored = SessionStamp.fromJson(original.toJson());

    expect(restored.token, token);
    expect(restored.role, 'admin');
    expect(restored.lastActivity, initial);

    expect(
      restored.isExpired(initial.subtract(const Duration(minutes: 1))),
      isTrue,
    );
  });

  testWidgets('idle session expires automatically', (tester) async {
    var now = initial;
    var expired = 0;

    final session = SessionActivity(
      onExpired: () => expired++,
      clock: () => now,
      storeOnDevice: false,
    );

    await session.begin(
      baseUrl: 'http://localhost:8000',
      token: token,
      role: 'user',
    );

    now = initial.add(const Duration(minutes: 59));

    await tester.pump(const Duration(minutes: 59));

    expect(expired, 0);

    now = initial.add(const Duration(hours: 1));

    await tester.pump(const Duration(minutes: 1));

    expect(expired, 1);

    await session.clear('http://localhost:8000');
  });

  testWidgets('activity extends deadline without idle polling', (tester) async {
    var now = initial;
    var expired = 0;
    var renewals = 0;

    final session = SessionActivity(
      onExpired: () => expired++,
      clock: () => now,
      storeOnDevice: false,
      resumeRequest: (base, token, role) async {
        renewals++;
        return <String, dynamic>{};
      },
    );

    await session.begin(
      baseUrl: 'http://localhost:8000',
      token: token,
      role: 'user',
    );

    now = initial.add(const Duration(minutes: 30));

    await tester.pump(const Duration(minutes: 30));

    expect(renewals, 0);

    session.activity();

    await tester.pump();

    expect(renewals, 1);

    now = initial.add(const Duration(minutes: 61));

    await tester.pump(const Duration(minutes: 31));

    expect(expired, 0);
    expect(renewals, 1);

    now = initial.add(const Duration(minutes: 90));

    await tester.pump(const Duration(minutes: 29));

    expect(expired, 1);

    await session.clear('http://localhost:8000');
  });
}
