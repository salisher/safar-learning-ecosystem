import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

const titles = {
  'guardian': 'Who is playing?',
  'teacher': 'Teacher',
  'therapist': 'Therapist',
  'admin': 'Admin',
};

void main() {
  for (final entry in titles.entries) {
    testWidgets(
      '${entry.key} sign-out, account switch and restart use the server role',
      (tester) async {
        final harness = AppHarness(signedIn: true);
        harness.serverChildren.add(childJson('first', 'Fictional Learner'));
        var account = entry.key;
        harness.http.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {
            ...meJson,
            'id': '${account}-account',
            'role': account,
          }),
        );

        await harness.pump(tester);
        expect(find.text(entry.value), findsOneWidget);
        final oldSpot = find.text('Fictional Learner');
        expect(oldSpot, account == 'admin' ? findsNothing : findsOneWidget);

        await tester.runAsync(harness.auth.signOut);
        await harness.settle(tester);
        expect(find.text('Your phone number'), findsOneWidget);
        expect(oldSpot, findsNothing);

        account = entry.key == 'teacher' ? 'guardian' : 'teacher';
        harness.serverChildren
          ..clear()
          ..add(childJson('second', 'Another Fictional Learner'));
        await tester.runAsync(
          () => harness.auth.verifyCode(userPhone, '654321'),
        );
        await harness.settle(tester);
        expect(find.text(titles[account]!), findsOneWidget);
        expect(find.text('Another Fictional Learner'), findsOneWidget);
        expect(oldSpot, findsNothing);

        final restarted = AppHarness(signedIn: true);
        restarted.serverChildren.addAll(harness.serverChildren);
        restarted.http.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {
            ...meJson,
            'id': '${entry.key}-account',
            'role': entry.key,
          }),
        );
        await restarted.pump(tester);
        expect(find.text(entry.value), findsOneWidget);
      },
    );
  }

  testWidgets('unconfirmed restart offers retry and cannot load staff data', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    var online = false;
    harness.http.on(
      'GET',
      '/auth/me',
      (_) => online
          ? FakeResponse(200, {...meJson, 'role': 'therapist'})
          : const FakeResponse.offline(),
    );
    await harness.pump(tester);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Therapist'), findsNothing);
    expect(
      harness.http.requests.where((request) => request.path == '/me/children'),
      isEmpty,
    );

    online = true;
    await tester.tap(find.text('Try again'));
    await harness.settle(tester);
    expect(find.text('Therapist'), findsOneWidget);
    expect(find.text('No children are shared with you yet.'), findsOneWidget);
  });

  testWidgets('teacher refresh removes a child when access changes', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    harness.serverChildren.add(childJson('one', 'Fictional Learner'));
    harness.http.on(
      'GET',
      '/auth/me',
      (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
    );
    await harness.pump(tester);
    expect(find.text('Fictional Learner'), findsOneWidget);
    harness.serverChildren.clear();
    await tester.tap(find.text('Refresh'));
    await harness.settle(tester);
    expect(find.text('Fictional Learner'), findsNothing);
    expect(
      find.text('Access has changed. Refresh to see what is available.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'last opened learner is restored for the same staff account only',
    (tester) async {
      AppHarness teacher(String id) {
        final harness = AppHarness(signedIn: true);
        harness.serverChildren.addAll([
          childJson('first', 'First Fictional Learner'),
          childJson('second', 'Second Fictional Learner'),
        ]);
        harness.http
          ..on(
            'GET',
            '/auth/me',
            (_) => FakeResponse(200, {...meJson, 'id': id, 'role': 'teacher'}),
          )
          ..on(
            'GET',
            '/children/second/assignments',
            (_) => const FakeResponse(200, []),
          )
          ..on('GET', '/practice-games', (_) => const FakeResponse(200, []));
        return harness;
      }

      final first = teacher('teacher-1');
      final firstLearner = find.byKey(const Key('staff-child-first'));
      final secondLearner = find.byKey(const Key('staff-child-second'));
      await first.pump(tester);
      await tester.ensureVisible(secondLearner);
      await tester.tap(secondLearner);
      await first.settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());

      final reopened = teacher('teacher-1');
      reopened.onboardingStore.values.addAll(first.onboardingStore.values);
      await reopened.pump(tester);
      expect(tester.widget<ListTile>(secondLearner).subtitle, isNotNull);
      expect(
        tester.getTopLeft(secondLearner).dy,
        lessThan(tester.getTopLeft(firstLearner).dy),
      );

      reopened.serverChildren.removeLast();
      await tester.tap(find.text('Refresh'));
      await reopened.settle(tester);
      expect(secondLearner, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      final other = teacher('teacher-2');
      other.onboardingStore.values.addAll(first.onboardingStore.values);
      await other.pump(tester);
      expect(tester.widget<ListTile>(secondLearner).subtitle, isNull);
      expect(
        tester.getTopLeft(firstLearner).dy,
        lessThan(tester.getTopLeft(secondLearner).dy),
      );
    },
  );
}
