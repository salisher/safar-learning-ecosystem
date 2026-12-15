// Slices 1 and 2, end to end against a real local backend. Shared by the device
// runner (integration_test/foundations_test.dart) and the host runner
// (test_e2e/foundations_backend_test.dart).
//
// It signs in through the real login screens (reading the debug-only dev code),
// onboards a first child through the onboarding screens, adds a sibling from the
// child picker, picks a child, then queues events through the debug screen and the
// queue, syncs them, re-sends them, and sends one event for a child this guardian
// can't play as. It prints the child ids and event ids so the rows can be checked in
// Postgres.
//
// Waits on real I/O let real time pass (`tester.runAsync`) and pump in between, so the
// same flow works under the host test binding (fake clock) and on a device.
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/api_client.dart';
import 'package:safar/app.dart';
import 'package:safar/events/queued_event.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/services.dart';
import 'package:uuid/uuid.dart';

Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('timed out waiting for $finder');
}

/// Runs [f] in the test's own zone (where the app's HTTP connections live) and keeps
/// real time moving until it completes.
Future<T> _io<T>(WidgetTester tester, Future<T> Function() f) async {
  var done = false;
  final future = f().whenComplete(() => done = true);
  final end = DateTime.now().add(const Duration(seconds: 30));
  while (!done && DateTime.now().isBefore(end)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  if (!done) throw TestFailure('timed out waiting for I/O');
  return future;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await _pumpUntil(tester, finder);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

/// Answers the onboarding questions through the screens.
Future<void> _onboard(
  WidgetTester tester, {
  required String childName,
  required bool askGuardian,
  String? newSchool,
}) async {
  await _tapKey(tester, 'consent-terms');
  await _tapKey(tester, 'consent-audio');
  await _tapKey(tester, 'onb-next');
  await _pumpUntil(tester, find.byKey(const Key('guardian-name')));
  if (askGuardian) {
    await tester.enterText(
      find.byKey(const Key('guardian-name')),
      'E2E Guardian',
    );
    await _tapKey(tester, 'choice-mother');
  } else {
    await _pumpUntil(tester, find.text('E2E Guardian'));
  }
  await _tapKey(tester, 'onb-next');
  await _pumpUntil(tester, find.byKey(const Key('child-name')));
  await tester.enterText(find.byKey(const Key('child-name')), childName);
  await _tapKey(tester, 'onb-next');

  await _tapKey(tester, 'dob-pick');
  await _pumpUntil(tester, find.byType(DatePickerDialog));
  final ok = MaterialLocalizations.of(
    tester.element(find.byType(DatePickerDialog)),
  ).okButtonLabel;
  await tester.tap(find.text(ok));
  await _pumpUntil(tester, find.byKey(const Key('dob-value')));
  await _tapKey(tester, 'onb-next');

  await _tapKey(tester, 'choice-other'); // area
  await _tapKey(tester, 'onb-next');
  if (newSchool != null) {
    await _tapKey(tester, 'choice-school');
    await _tapKey(tester, 'onb-next');
    await _tapKey(tester, 'school-not-listed');
    await _pumpUntil(tester, find.byKey(const Key('school-new-name')));
    await tester.enterText(find.byKey(const Key('school-new-name')), newSchool);
    await _tapKey(tester, 'onb-next');
    await _tapKey(tester, 'choice-2'); // grade
    await _tapKey(tester, 'onb-next');
  } else {
    await _tapKey(tester, 'choice-home_school');
    await _tapKey(tester, 'onb-next');
  }
  await _tapKey(tester, 'choice-urdu');
  await _tapKey(tester, 'choice-english');
  await _tapKey(tester, 'onb-next');
  await _tapKey(tester, 'choice-female'); // gender
  await _tapKey(tester, 'onb-next');
  await _tapKey(tester, 'onb-skip'); // avatar
  await _tapKey(tester, 'onb-submit');
}

/// [services] must be fresh: signed out, with an empty queue.
Future<void> runFoundationsFlow(WidgetTester tester, Services services) async {
  final queue = services.queue!;
  // Manual syncs only, so every count below is deterministic.
  services.auth.addListener(queue.stop);

  // English, chosen explicitly: the finders below read English text.
  await _io(tester, () => services.locale.set(AppLanguage.english));
  await tester.pumpWidget(SafarApp(services: services));
  await tester.pump();

  // 1. Sign in through the real screens, with a random test number each run.
  final rnd = Random();
  final local = '0300${List.generate(7, (_) => rnd.nextInt(10)).join()}';
  final phone = '+92${local.substring(1)}';
  await tester.enterText(find.byKey(const Key('phone-field')), local);
  await tester.tap(find.byKey(const Key('send-code')));
  await _pumpUntil(tester, find.byKey(const Key('dev-code')));

  final devText = tester.widget<Text>(find.byKey(const Key('dev-code'))).data!;
  final code = RegExp(r'\d{6}').firstMatch(devText)!.group(0)!;
  await tester.enterText(find.byKey(const Key('code-field')), code);
  await tester.tap(find.byKey(const Key('verify-code')));
  // A new guardian has no children, so onboarding starts.
  await _pumpUntil(tester, find.byKey(const Key('consent-terms')));
  final first = await _io(tester, services.auth.tokenStore.read);
  expect(first?.refreshToken, isNotNull, reason: 'both tokens stored');
  expect(first?.accessExpiresAt, isNotNull);
  expect(services.auth.user?.role, 'guardian');

  // 1b. Refresh: concurrent callers share one rotation, and the new pair is saved.
  final refreshes = await _io(
    tester,
    () => Future.wait([
      services.api.refresh(staleAccessToken: first!.accessToken),
      services.api.refresh(staleAccessToken: first.accessToken),
    ]),
  );
  expect(refreshes, everyElement(RefreshResult.refreshed));
  final second = await _io(tester, services.auth.tokenStore.read);
  expect(second!.refreshToken, isNot(first!.refreshToken));
  expect(second.accessToken, isNot(first.accessToken));
  expect(
    (await _io(tester, services.api.me)).role,
    'guardian',
    reason: 'the new access token works',
  );

  // 2. Onboard the first child through the screens, then add a sibling from the
  // picker (no guardian question the second time).
  final tag = local.substring(7);
  await _onboard(
    tester,
    childName: 'E2E Ali $tag',
    askGuardian: true,
    newSchool: 'E2E School $tag',
  );
  await _pumpUntil(tester, find.byKey(const Key('add-child')));
  expect(find.text('E2E Ali $tag'), findsOneWidget);
  await _tapKey(tester, 'add-child');
  await _pumpUntil(tester, find.byKey(const Key('consent-terms')));
  await _onboard(tester, childName: 'E2E Sara $tag', askGuardian: false);
  // Back on the picker (the review screen also shows the name, so wait for the
  // picker first).
  await _pumpUntil(tester, find.byKey(const Key('add-child')));
  await _pumpUntil(tester, find.text('E2E Sara $tag'));
  expect(find.text('E2E Ali $tag'), findsOneWidget);
  final kids = services.children.children;
  expect(kids.map((c) => c.name), ['E2E Ali $tag', 'E2E Sara $tag']);

  // Pick the first child; the debug screen is pre-filled with their id.
  await tester.tap(find.text('E2E Ali $tag'));
  await _pumpUntil(tester, find.byKey(const Key('signed-in')));
  final childId = kids.first.id;
  expect(phone, endsWith(tag));

  // 3. Queue 3 events through the debug screen and sync them from it.
  await tester.tap(find.byKey(const Key('open-queue')));
  await _pumpUntil(tester, find.byKey(const Key('add-test-events')));
  await tester.tap(find.byKey(const Key('add-test-events')));
  await _pumpUntil(tester, find.text('Waiting to send: 3'));
  await tester.tap(find.byKey(const Key('sync-now')));
  await _pumpUntil(tester, find.text('Waiting to send: 0'));
  expect(queue.lastSync!.ok, isTrue);
  expect(queue.lastSync!.delivered, 3);
  expect(find.textContaining('3 new'), findsOneWidget);

  // 4. Idempotent re-send: the same 3 events (same event_ids) go a second time, as
  // if the first response had been lost.
  final session = await _io(
    tester,
    () => services.api.startSession(childId, null),
  );
  final run = await _io(
    tester,
    () => services.api.startRun(
      sessionId: session,
      activity: 'stars_not_clouds',
      version: '2.0.0',
      dayIndex: null,
    ),
  );
  QueuedEvent trial(String child, Map<String, dynamic> payload) =>
      QueuedEvent.create(
        childId: child,
        sessionId: session,
        activityRunId: run,
        activity: 'stars_not_clouds',
        eventType: 'response',
        payload: payload,
      );
  final again = [
    for (var i = 0; i < 3; i++)
      trial(childId, {
        'trial_type': 'go',
        'responded': true,
        'reaction_ms': 300 + i,
      }),
  ];
  for (final e in again) {
    await _io(tester, () => queue.enqueue(e));
  }
  var outcome = await _io(tester, queue.syncNow);
  expect(outcome.delivered, 3);
  for (final e in again) {
    await _io(tester, () => queue.store.add(e));
  }
  await _io(tester, queue.refreshCounts);
  expect(queue.pendingCount, 3);
  outcome = await _io(tester, queue.syncNow);
  expect(outcome.ok, isTrue);
  expect(outcome.delivered, 0);
  expect(outcome.duplicates, 3);
  expect(queue.pendingCount, 0);

  // 5. An event for a child this guardian can't play as is refused, and kept.
  await _io(
    tester,
    () => queue.enqueue(
      trial(const Uuid().v4(), {
        'trial_type': 'nogo',
        'responded': false,
        'reaction_ms': null,
      }),
    ),
  );
  outcome = await _io(tester, queue.syncNow);
  expect(outcome.ok, isTrue);
  expect(outcome.parked, 1);
  expect(queue.parkedCount, 1);
  expect(queue.pendingCount, 0);

  // 6. Sign out from the home screen: the refresh token is revoked on the server.
  await tester.pageBack();
  await tester.pumpAndSettle();
  final beforeLogout = (await _io(tester, services.auth.tokenStore.read))!;
  await _tapKey(tester, 'sign-out');
  await _pumpUntil(tester, find.byKey(const Key('phone-field')));
  expect(await _io(tester, services.auth.tokenStore.read), isNull);
  final status = await _io(
    tester,
    () => services.api.dio
        .post<dynamic>(
          '/auth/refresh',
          data: {'refresh_token': beforeLogout.refreshToken},
        )
        .then(
          (r) => r.statusCode,
          onError: (Object e) {
            return (e as DioException).response?.statusCode;
          },
        ),
  );
  expect(status, 401, reason: 'logout revoked the refresh token');
  await tester.pumpWidget(const SizedBox());
  // Let the HTTP client's idle keep-alive timer run out.
  services.api.dio.close(force: true);
  await tester.pump(const Duration(seconds: 20));
}
