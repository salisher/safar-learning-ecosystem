import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/auth/auth_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  test(
    'refused account confirmation after OTP leaves the device signed out',
    () async {
      final h = AppHarness();
      h.http
        ..on('GET', '/auth/me', (_) => const FakeResponse(401))
        ..on('POST', '/auth/refresh', (_) => const FakeResponse(401));
      await h.auth.verifyCode(userPhone, '654321');
      expect(h.auth.status, AuthStatus.signedOut);
      expect(await h.tokens.read(), isNull);
      expect(h.http.requests.where((r) => r.path == '/auth/me'), hasLength(1));
    },
  );

  test(
    'a 401 with a freshly rotated token ends repeated confirmation attempts',
    () async {
      final h = AppHarness(signedIn: true);
      h.http
        ..on('GET', '/auth/me', (_) => const FakeResponse(401))
        ..on(
          'POST',
          '/auth/refresh',
          (_) => const FakeResponse(200, {
            'user_id': userId,
            'role': 'teacher',
            'access_token': 'new-jwt',
            'refresh_token': 'new-refresh',
            'expires_in': 3600,
          }),
        );
      await h.auth.restore();
      await h.auth.restore();
      expect(h.auth.status, AuthStatus.signedOut);
      expect(await h.tokens.read(), isNull);
      expect(h.http.requests.where((r) => r.path == '/auth/me'), hasLength(2));
      expect(
        h.http.requests.where((r) => r.path == '/auth/refresh'),
        hasLength(1),
      );
    },
  );

  testWidgets('sign-out stays available while retrying account confirmation', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    h.http.on('GET', '/auth/me', (_) => const FakeResponse.offline());
    await h.pump(tester);
    h.http.latency = const Duration(seconds: 3);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    final signOut = find.widgetWithText(TextButton, 'Sign out');
    expect(tester.widget<TextButton>(signOut).onPressed, isNotNull);
    h.http.latency = Duration.zero;
    await tester.tap(signOut);
    await h.settle(tester);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(h.auth.status, AuthStatus.signedOut);
  });
}
