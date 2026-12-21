import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/config.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/onboarding/onboarding_controller.dart';
import 'package:safar/ui/onboarding/onboarding_flow.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

OnboardingController _controller(WidgetTester tester) =>
    tester.widget<OnboardingFlow>(find.byType(OnboardingFlow)).controller;

Future<void> _next(WidgetTester tester, AppHarness h) async {
  await tester.ensureVisible(find.byKey(const Key('onb-next')));
  await tester.tap(find.byKey(const Key('onb-next')));
  await h.settle(tester);
}

Future<void> _choose(WidgetTester tester, AppHarness h, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await h.settle(tester);
}

/// Answers every question through the screens, as a guardian would.
Future<void> _answerAll(
  WidgetTester tester,
  AppHarness h, {
  bool prefilledGuardian = false,
  String name = 'Ali',
}) async {
  await _choose(tester, h, 'consent-terms');
  await _next(tester, h);
  if (prefilledGuardian) {
    expect(find.text('Amina'), findsOneWidget);
  } else {
    await tester.enterText(find.byKey(const Key('guardian-name')), 'Amina');
    await _choose(tester, h, 'choice-mother');
  }
  await _next(tester, h);
  await tester.enterText(find.byKey(const Key('child-name')), name);
  await _next(tester, h);

  await tester.tap(find.byKey(const Key('dob-pick')));
  await tester.pumpAndSettle();
  final ok = MaterialLocalizations.of(
    tester.element(find.byType(DatePickerDialog)),
  ).okButtonLabel;
  await tester.tap(find.text(ok));
  await h.settle(tester);
  await _next(tester, h);

  await _choose(tester, h, 'choice-lahore');
  await _next(tester, h);
  await _choose(tester, h, 'choice-school');
  await _next(tester, h);

  final requests = h.http.requests.where(
    (r) => r.path == '/onboarding/options',
  );
  expect(requests.first.headers['Authorization'], 'Bearer jwt');
  final before = requests.length;
  final search = find.byKey(const Key('school-search'));
  await tester.enterText(search, ' ci ');
  await tester.pump(const Duration(milliseconds: 400));
  await h.settle(tester);
  expect(requests.length, before);
  await tester.enterText(search, ' cit ');
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 10)),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await h.settle(tester);
  expect(requests.last.query['q'], 'cit');
  expect(requests.last.headers['Authorization'], 'Bearer jwt');
  await _choose(tester, h, 'school-a1b2c3d4-0000-4000-8000-000000000001');
  await _next(tester, h);
  await _choose(tester, h, 'choice-3');
  await _next(tester, h);
  await _choose(tester, h, 'choice-urdu');
  await _choose(tester, h, 'choice-punjabi');
  await _next(tester, h);
  await tester.tap(find.byKey(const Key('onb-skip')));
  await h.settle(tester);
  await _choose(tester, h, 'choice-owl');
  await _next(tester, h);
}

void main() {
  test('the configured school search minimum cannot go below three', () {
    expect(AppConfig.schoolSearchMinLength, greaterThanOrEqualTo(3));
  });

  testWidgets('school results are capped and editing clears the selection', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    final c = _controller(tester);
    c.update((a) => a.schooling = 'school');
    c.goTo(OnboardingStep.school);
    await h.settle(tester);
    h.http.on(
      'GET',
      '/onboarding/options',
      (_) => FakeResponse(200, {
        ...optionsJson,
        'schools': [
          for (var i = 1; i <= 21; i++)
            {'id': 's$i', 'name': 'City $i', 'area': 'lahore'},
        ],
      }),
    );
    final search = find.byKey(const Key('school-search'));
    await tester.enterText(search, 'City');
    await tester.pump(const Duration(milliseconds: 400));
    await h.settle(tester);
    expect(find.byKey(const Key('school-s20')), findsOneWidget);
    expect(find.byKey(const Key('school-s21')), findsNothing);
    await _choose(tester, h, 'school-s1');
    expect(c.answers.schoolId, 's1');
    await tester.enterText(search, 'Ci');
    await h.settle(tester);
    expect(c.answers.schoolId, isNull);
    expect(c.answers.schoolName, isEmpty);
    expect(find.byKey(const Key('school-s1')), findsNothing);
    await _next(tester, h);
    expect(c.step, OnboardingStep.school);
    await _choose(tester, h, 'school-not-listed');
    expect(c.answers.schoolIsNew, isTrue);
    expect(c.answers.schoolName, 'Ci');
  });

  testWidgets('first child: every question, then the picker', (tester) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = AppHarness(signedIn: true);
    await h.pump(tester);

    expect(find.byKey(const Key('consent-terms')), findsOneWidget);
    // 10 questions until "school" adds the school and class questions.
    expect(find.text('Question 1 of 10'), findsOneWidget);

    // Terms must be accepted, said kindly.
    await _next(tester, h);
    expect(
      find.text('To continue, please agree to the terms.'),
      findsOneWidget,
    );
    expect(_controller(tester).step, OnboardingStep.consent);

    await _answerAll(tester, h);
    expect(find.text('Check your answers'), findsOneWidget);
    expect(find.text('Question 12 of 12'), findsOneWidget);
    expect(find.textContaining('City School'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);

    final body = h.onboardingBodies.single;
    expect(body['guardian_phone'], userPhone);
    expect(body['guardian_name'], 'Amina');
    expect(body['guardian_relationship'], 'mother');
    expect(body['child_name'], 'Ali');
    expect(body['area'], 'lahore');
    expect(body['schooling'], 'school');
    expect(body['school_id'], 'a1b2c3d4-0000-4000-8000-000000000001');
    expect(body['grade'], '3');
    expect(body['home_languages'], ['urdu', 'punjabi']);
    expect(body['gender'], isNull);
    expect(body['avatar'], 'owl');
    expect((body['consent'] as Map)['terms'], isTrue);

    // Home language Urdu and no language chosen yet: the app switches to Urdu.
    expect(h.locale.language, AppLanguage.urdu);
    expect(find.text('کون کھیل رہا ہے؟'), findsOneWidget); // "Who is playing?"
    expect(find.text('Ali'), findsOneWidget);
    expect(await h.onboardingStore.readDraft(userId), isNull);
  });

  testWidgets('a chosen language is kept after onboarding', (tester) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = AppHarness(signedIn: true);
    await h.locale.set(AppLanguage.romanUrdu);
    await h.pump(tester);
    await _answerAll(tester, h);
    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);
    expect(h.locale.language, AppLanguage.romanUrdu);
    expect(find.text('Kaun khel raha hai?'), findsOneWidget);
  });

  testWidgets('adding a sibling prefills guardian details from the API', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = AppHarness(signedIn: true);
    await h.locale.set(AppLanguage.english);
    await h.pump(tester);
    await _answerAll(tester, h);
    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);

    await tester.tap(find.byKey(const Key('add-child')));
    await h.settle(tester);
    expect(find.text('Add a child'), findsWidgets);
    expect(find.text('Question 1 of 10'), findsOneWidget);

    await _answerAll(tester, h, prefilledGuardian: true, name: 'Sara');
    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);

    expect(h.onboardingBodies, hasLength(2));
    expect(h.onboardingBodies.last['guardian_name'], 'Amina');
    expect(h.onboardingBodies.last['guardian_relationship'], 'mother');
    expect(find.text('Who is playing?'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Sara'), findsOneWidget);

    await tester.tap(find.text('Sara'));
    await h.settle(tester);
    expect(find.text('Sara is playing'), findsOneWidget);
  });

  testWidgets('back on the first sibling question returns to the picker', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    h.serverChildren.add(childJson('c1', 'Ali'));
    await h.pump(tester);
    await tester.tap(find.byKey(const Key('add-child')));
    await h.settle(tester);
    await tester.tap(find.byKey(const Key('onb-back')));
    await h.settle(tester);
    expect(find.text('Who is playing?'), findsOneWidget);
  });

  testWidgets('the server\'s 422 messages appear next to their question', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = AppHarness(signedIn: true);
    h.onboardingReply = const FakeResponse(422, {
      'detail': [
        {
          'loc': ['body'],
          'msg':
              'Value error, date of birth implies age 13, which is outside the '
              'supported range 5-12',
          'type': 'value_error',
        },
      ],
    });
    await h.pump(tester);
    await _answerAll(tester, h);
    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);

    expect(_controller(tester).step, OnboardingStep.dateOfBirth);
    expect(find.textContaining('date of birth implies age 13'), findsOneWidget);
    expect(find.text('Who is playing?'), findsNothing);
  });

  testWidgets('offline on submit keeps everything and says so', (tester) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    await _answerAll(tester, h);
    h.onboardingReply = const FakeResponse.offline();
    await tester.tap(find.byKey(const Key('onb-submit')));
    await h.settle(tester);
    expect(find.textContaining("Can't reach Safar"), findsOneWidget);
    expect(find.textContaining('saved on this device'), findsOneWidget);
    expect(find.text('Reconnect and save'), findsOneWidget);
    expect(_controller(tester).step, OnboardingStep.review);
  });

  testWidgets('stable validation codes follow loc and the selected language', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    final c = _controller(tester);
    c.update(
      (a) => a
        ..consentTerms = true
        ..guardianName = 'Amina'
        ..guardianRelationship = 'mother'
        ..childName = 'Ali'
        ..dateOfBirth = DateTime(DateTime.now().year - 8, 1, 1)
        ..area = 'lahore'
        ..schooling = 'school'
        ..schoolId = 'a1b2c3d4-0000-4000-8000-000000000001'
        ..grade = '3'
        ..homeLanguages = ['urdu'],
    );
    for (final (field, code, step) in [
      ('date_of_birth', 'age_out_of_range', OnboardingStep.dateOfBirth),
      ('school_name', 'school_required', OnboardingStep.school),
      ('school_id', 'school_not_found', OnboardingStep.school),
    ]) {
      c.goTo(OnboardingStep.review);
      h.onboardingReply = FakeResponse(422, {
        'detail': [
          {
            'loc': ['body', field],
            'type': code,
            'msg': 'Raw fallback',
          },
        ],
      });
      await h.settle(tester);
      await _choose(tester, h, 'onb-submit');
      expect(c.step, step);
      expect(c.answers.childName, 'Ali');
      for (final language in AppLanguage.values) {
        await h.locale.set(language);
        await h.settle(tester);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(OnboardingFlow)),
        );
        final message = switch (code) {
          'age_out_of_range' => l10n.onbDobOutOfRange,
          'school_required' => l10n.onbSchoolRequired,
          _ => l10n.onbSchoolNotFound,
        };
        expect(find.text(message), findsOneWidget);
        expect(find.text('Raw fallback'), findsNothing);
      }
    }
  });

  testWidgets('the draft survives closing the app mid-flow', (tester) async {
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    await _choose(tester, h, 'consent-terms');
    await _next(tester, h);
    await tester.enterText(find.byKey(const Key('guardian-name')), 'Amina');
    await _choose(tester, h, 'choice-father');
    await _next(tester, h);
    await tester.enterText(find.byKey(const Key('child-name')), 'Zara');
    await h.settle(tester);

    // "Restart": a new app over the same device storage.
    await tester.pumpWidget(const SizedBox());
    final again = AppHarness(signedIn: true);
    again.onboardingStore.values.addAll(h.onboardingStore.values);
    await again.pump(tester);

    expect(_controller(tester).step, OnboardingStep.childName);
    expect(find.text('Zara'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onb-back')));
    await again.settle(tester);
    expect(find.text('Amina'), findsOneWidget);
  });

  testWidgets('signing out clears the draft', (tester) async {
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    await _choose(tester, h, 'consent-terms');
    expect(await h.onboardingStore.readDraft(userId), isNotNull);
    await tester.runAsync(h.auth.signOut);
    await h.settle(tester);
    expect(await h.onboardingStore.readDraft(userId), isNull);
  });

  testWidgets('a date outside 5 to 12 gets a kind message', (tester) async {
    final h = AppHarness(signedIn: true);
    await h.pump(tester);
    final c = _controller(tester);
    c.update((a) => a.dateOfBirth = DateTime.now());
    c.goTo(OnboardingStep.dateOfBirth);
    await h.settle(tester);
    await _next(tester, h);
    expect(
      find.text(
        "Safar is made for children aged 5 to 12, so this date can't be used. "
        'Please check it.',
      ),
      findsOneWidget,
    );
  });

  group('every screen, every language, every size', () {
    for (final (name, size) in [
      ('tablet landscape', const Size(2560, 1600)),
      ('tablet portrait', const Size(1600, 2560)),
      ('phone portrait', const Size(1080, 2400)),
    ]) {
      testWidgets('no overflow and the right direction: $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final h = AppHarness(signedIn: true);
        await h.pump(tester);
        final c = _controller(tester);
        c.update(
          (a) => a
            ..consentTerms = true
            ..guardianName = 'Amina'
            ..guardianRelationship = 'mother'
            ..childName = 'Muhammad Abdullah'
            ..dateOfBirth = DateTime(2018, 5, 1)
            ..area = 'rawalpindi'
            ..schooling = 'school'
            ..schoolIsNew = true
            ..schoolName = 'The Government Girls High School No. 2'
            ..grade = 'playgroup'
            ..homeLanguages = ['urdu', 'english', 'punjabi', 'pashto']
            ..gender = 'prefer_not_to_say'
            ..avatar = 'robot',
        );
        for (final language in AppLanguage.values) {
          await h.locale.set(language);
          for (final step in c.steps) {
            c.goTo(step);
            await h.settle(tester);
            expect(
              tester.takeException(),
              isNull,
              reason: '${step.name} in ${language.name} at $name',
            );
            final dir = Directionality.of(
              tester.element(find.byKey(const Key('onb-position'))),
            );
            expect(dir, language.textDirection, reason: step.name);
          }
          // An error message on screen too.
          c.goTo(OnboardingStep.consent);
          c.update((a) => a.consentTerms = false);
          c.next();
          await h.settle(tester);
          expect(tester.takeException(), isNull);
          c.update((a) => a.consentTerms = true);
        }
        // The picker, with long names.
        h.serverChildren.addAll([
          childJson('c1', 'Muhammad Abdullah Khan', avatar: 'fox'),
          childJson('c2', 'Zara'),
          childJson('c3', 'Ayesha Siddiqa', avatar: 'star'),
        ]);
        await tester.runAsync(h.children.refresh);
        await h.settle(tester);
        for (final language in AppLanguage.values) {
          await h.locale.set(language);
          await h.settle(tester);
          expect(find.byKey(const Key('add-child')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  testWidgets(
    'narrow setup scrolls with large Urdu text and an open keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 560);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final h = AppHarness(signedIn: true);
      await h.pump(tester);
      await h.locale.set(AppLanguage.urdu);
      final controller = _controller(tester);
      controller.goTo(OnboardingStep.childName);
      await h.settle(tester);

      final input = find.descendant(
        of: find.byKey(const Key('child-name')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(input);
      await tester.enterText(input, 'Amina');
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.answers.childName, 'Amina');

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      final next = find.byKey(const Key('onb-next'));
      expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
      expect(Directionality.of(tester.element(next)), TextDirection.rtl);
    },
  );
}
