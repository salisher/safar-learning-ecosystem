import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/auth/auth_controller.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

Future<void> _enterPhoneAndSend(WidgetTester tester, String phone) async {
  await tester.enterText(find.byKey(const Key('phone-field')), phone);
  await tester.tap(find.byKey(const Key('send-code')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone → code → signed in, with the dev code shown in debug', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);

    expect(find.text('Your phone number'), findsOneWidget);
    await _enterPhoneAndSend(tester, '0300-1234567');

    expect(
      (h.http.requests.single.data as Map)['phone'],
      '+923001234567',
      reason: 'normalised before sending',
    );
    expect(find.byKey(const Key('code-field')), findsOneWidget);
    expect(find.textContaining('654321'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('code-field')), '654321');
    await tester.tap(find.byKey(const Key('verify-code')));
    await h.settle(tester);

    // No children yet, so onboarding starts.
    expect(find.byKey(const Key('consent-terms')), findsOneWidget);
    expect((await h.tokens.read())?.accessToken, 'jwt');
    expect((await h.tokens.read())?.refreshToken, 'refresh-1');
  });

  testWidgets('an invalid phone number is caught without a request', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);

    await _enterPhoneAndSend(tester, '12345');

    expect(find.textContaining('Pakistani mobile number'), findsOneWidget);
    expect(h.http.requests, isEmpty);
  });

  testWidgets('the debug picker fills each seeded number and waits for Send', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);

    final picker = find.byKey(const Key('dev-accounts'));
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('phone-field'));
    for (final (role, phone) in [
      ('guardian', '03000000010'),
      ('teacher', '03000000003'),
      ('therapist', '03000000002'),
      ('admin', '03000000001'),
    ]) {
      final account = find.byKey(Key('dev-account-$role'));
      await tester.ensureVisible(account);
      await tester.tap(account);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, phone);
      expect(h.http.requests, isEmpty);
    }

    final send = find.byKey(const Key('send-code'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(h.http.requests.single.path, '/auth/otp/request');
    expect((h.http.requests.single.data as Map)['phone'], '+923000000001');
    expect(find.byKey(const Key('code-field')), findsOneWidget);
  });

  testWidgets('a wrong code shows a gentle message and stays signed out', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);
    await _enterPhoneAndSend(tester, '03001234567');

    await tester.enterText(find.byKey(const Key('code-field')), '111111');
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();

    expect(find.textContaining("didn't work"), findsOneWidget);
    expect(h.auth.status, AuthStatus.signedOut);
    expect(await h.tokens.read(), isNull);
  });

  testWidgets('a short code is caught without a request', (tester) async {
    final h = AppHarness();
    await h.pump(tester);
    await _enterPhoneAndSend(tester, '03001234567');
    h.http.requests.clear();

    await tester.enterText(find.byKey(const Key('code-field')), '123');
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();

    expect(find.text('The code has 6 digits.'), findsOneWidget);
    expect(h.http.requests, isEmpty);
  });

  testWidgets('offline shows the connection message', (tester) async {
    final h = AppHarness();
    h.http.on('POST', '/auth/otp/request', (_) => const FakeResponse.offline());
    await h.pump(tester);

    await _enterPhoneAndSend(tester, '03001234567');

    expect(find.textContaining("Can't reach Safar"), findsOneWidget);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('a stalled OTP request clears the spinner and can be retried', (
    tester,
  ) async {
    final h = AppHarness(publicRequestTimeout: const Duration(seconds: 1));
    await h.pump(tester);
    h.http.latency = const Duration(seconds: 2);
    await tester.enterText(find.byKey(const Key('phone-field')), '03001234567');
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining("Can't reach Safar"), findsOneWidget);
    expect(h.http.requests.length, 1);

    h.http.latency = Duration.zero;
    await tester.tap(find.byKey(const Key('send-code')));
    await h.settle(tester);
    expect(find.byKey(const Key('code-field')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('"use a different number" goes back to the phone screen', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);
    await _enterPhoneAndSend(tester, '03001234567');

    await tester.tap(find.byKey(const Key('change-number')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('resend keeps a typed code on failure and clears it on success', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);
    await _enterPhoneAndSend(tester, '03001234567');
    final code = find.byKey(const Key('code-field'));
    final resend = find.byKey(const Key('resend-code'));
    await tester.enterText(code, '123456');
    h.http.on('POST', '/auth/otp/request', (_) => const FakeResponse.offline());
    await tester.ensureVisible(resend);
    await tester.tap(resend);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(code).controller!.text, '123456');
    expect(find.textContaining("Can't reach Safar"), findsOneWidget);

    h.http.on(
      'POST',
      '/auth/otp/request',
      (_) => const FakeResponse(200, {'sent': true, 'dev_code': '321654'}),
    );
    await tester.ensureVisible(resend);
    await tester.tap(resend);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(code).controller!.text, isEmpty);
    expect(find.textContaining('321654'), findsOneWidget);
    expect(
      find.text('A new code was sent. Use the latest code.'),
      findsOneWidget,
    );
  });

  testWidgets('Urdu is right-to-left; Roman Urdu is left-to-right', (
    tester,
  ) async {
    final h = AppHarness();
    await h.pump(tester);

    Future<void> pick(String key) async {
      await tester.tap(find.byKey(const Key('language-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)).last);
      await tester.pumpAndSettle();
    }

    TextDirection direction() =>
        Directionality.of(tester.element(find.byType(Scaffold)));

    await pick('language-urdu');
    expect(find.text('آپ کا فون نمبر'), findsOneWidget);
    expect(direction(), TextDirection.rtl);
    expect(h.languages.value, 'urdu', reason: 'the choice is saved');

    await pick('language-romanUrdu');
    expect(find.text('Aap ka phone number'), findsOneWidget);
    expect(direction(), TextDirection.ltr);

    await pick('language-english');
    expect(find.text('Your phone number'), findsOneWidget);
  });

  testWidgets('a saved token opens straight to the child picker', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    h.serverChildren.add(childJson('c1', 'Ali'));
    await h.pump(tester);
    expect(find.text('Who is playing?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('picker-sign-out')));
    await h.settle(tester);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(await h.tokens.read(), isNull);
    final logout = h.http.requests.where((r) => r.path == '/auth/logout');
    expect(logout.single.data, {'refresh_token': 'refresh-1'});
  });

  for (final (name, size) in [
    ('tablet landscape', const Size(2560, 1600)),
    ('tablet portrait', const Size(1600, 2560)),
    ('phone portrait', const Size(1080, 2400)),
  ]) {
    testWidgets('lays out without overflow: $name, all languages', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final h = AppHarness();
      await h.pump(tester);
      for (final language in AppLanguage.values) {
        await h.locale.set(language);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await _enterPhoneAndSend(tester, '03001234567');
      for (final language in AppLanguage.values) {
        await h.locale.set(language);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
