import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/onboarding/onboarding_answers.dart';
import 'package:safar/onboarding/onboarding_store.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  testWidgets(
    'child picker highlights unfinished sibling draft and lets guardian resume or start fresh',
    (tester) async {
      final h = AppHarness(signedIn: true);
      h.serverChildren.add(childJson('child-1', 'Ali'));
      final draftAnswers = OnboardingAnswers()
        ..consentTerms = true
        ..guardianName = 'Amina'
        ..guardianRelationship = 'mother'
        ..childName = 'Zara';
      await tester.runAsync(
        () => h.onboardingStore.writeDraft(
          OnboardingDraft(
            userId: meJson['id'] as String,
            forSibling: true,
            stepName: 'childName',
            answers: draftAnswers,
          ),
        ),
      );

      await h.pump(tester);
      expect(find.text('Resume adding a child'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-child')));
      await h.settle(tester);
      expect(find.byKey(const Key('onb-draft-restored')), findsOneWidget);
      expect(find.text('Zara'), findsOneWidget);

      await tester.tap(find.byKey(const Key('onb-discard-draft')));
      await h.settle(tester);
      expect(find.byKey(const Key('onb-draft-restored')), findsNothing);
      expect(find.byKey(const Key('consent-terms')), findsOneWidget);
      final remaining = await tester.runAsync(
        () => h.onboardingStore.readDraft(meJson['id'] as String),
      );
      expect(remaining, isNull);
    },
  );

  testWidgets(
    'guardian edits child profile with inline validation, offline retry, and consent without touching sibling draft',
    (tester) async {
      final h = AppHarness(signedIn: true);
      h.serverChildren.add(childJson('child-1', 'Ali'));

      // Pre-save an unrelated sibling draft to prove editing never mixes with drafts.
      final draft = OnboardingDraft(
        userId: meJson['id'] as String,
        forSibling: true,
        stepName: 'childName',
        answers: OnboardingAnswers()..childName = 'Unfinished Sibling',
      );
      await tester.runAsync(() => h.onboardingStore.writeDraft(draft));

      var online = false;
      Map<String, dynamic>? patchedBody;
      Map<String, dynamic>? consentBody;
      h.http
        ..on('PATCH', '/children/child-1', (request) {
          if (!online) return const FakeResponse.offline();
          patchedBody = Map<String, dynamic>.from(request.data as Map);
          h.serverChildren[0] = {
            ...h.serverChildren[0],
            'name': patchedBody!['name'] ?? h.serverChildren[0]['name'],
            'avatar': patchedBody!['avatar'] ?? h.serverChildren[0]['avatar'],
          };
          return FakeResponse(200, h.serverChildren[0]);
        })
        ..on('POST', '/children/child-1/consent', (request) {
          consentBody = Map<String, dynamic>.from(request.data as Map);
          return const FakeResponse(200, {'id': 'consent-2'});
        });

      await h.pump(tester);
      await tester.tap(find.byKey(const Key('edit-child-child-1')));
      await h.settle(tester);

      // Empty name fails inline validation without calling PATCH.
      await tester.enterText(find.byKey(const Key('edit-child-name')), '   ');
      final save = find.byKey(const Key('edit-child-save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      expect(find.textContaining('name'), findsWidgets);
      expect(patchedBody, isNull);

      // Fill valid name, pick avatar, toggle consent update.
      await tester.enterText(
        find.byKey(const Key('edit-child-name')),
        'Ali Updated',
      );
      await tester.pump();
      final star = find.byKey(const Key('edit-avatar-star'));
      await tester.ensureVisible(star);
      await tester.pumpAndSettle();
      await tester.tap(star);
      await tester.pumpAndSettle();

      final consentToggle = find.byKey(const Key('edit-consent-toggle'));
      await tester.ensureVisible(consentToggle);
      await tester.pumpAndSettle();
      await tester.tap(consentToggle);
      await tester.pumpAndSettle();
      final audioBox = find.byKey(const Key('edit-consent-audio'));
      await tester.ensureVisible(audioBox);
      await tester.pumpAndSettle();
      await tester.tap(audioBox);
      await tester.pumpAndSettle();

      // Offline save keeps edits and offers Reconnect and save.
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await h.settle(tester);
      expect(find.text('Reconnect and save'), findsOneWidget);
      expect(patchedBody, isNull);

      // Reconnect and save succeeds and refreshes the picker.
      online = true;
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await h.settle(tester);

      expect(patchedBody, {'name': 'Ali Updated', 'avatar': 'star'});
      expect(consentBody, {
        'version': '1.0',
        'audio': true,
        'video': false,
        'teacher_share': false,
      });
      expect(find.text('Ali Updated'), findsOneWidget);

      // Sibling draft is completely preserved and unmixed.
      final preserved = await tester.runAsync(
        () => h.onboardingStore.readDraft(meJson['id'] as String),
      );
      expect(preserved?.answers.childName, 'Unfinished Sibling');
    },
  );

  testWidgets(
    'switching children keeps Today schedules and progress completely isolated',
    (tester) async {
      final h = AppHarness(signedIn: true);
      h.serverChildren.addAll([
        childJson('child-a', 'Ali'),
        childJson('child-b', 'Sara'),
      ]);
      h.http
        ..on(
          'GET',
          '/children/child-a/today',
          (_) => const FakeResponse(200, {
            'phase': 'week1',
            'day_index': 2,
            'activities': ['watch_the_pond'],
          }),
        )
        ..on(
          'GET',
          '/children/child-a/week1-progress',
          (_) => const FakeResponse(200, {
            'total_days': 7,
            'completed_day_indices': [1],
          }),
        )
        ..on(
          'GET',
          '/children/child-b/today',
          (_) => const FakeResponse(200, {
            'phase': 'week1',
            'day_index': 1,
            'activities': ['which_word'],
          }),
        )
        ..on(
          'GET',
          '/children/child-b/week1-progress',
          (_) => const FakeResponse(200, {
            'total_days': 7,
            'completed_day_indices': [],
          }),
        );

      await h.pump(tester);
      await tester.tap(find.byKey(const Key('child-child-a')));
      await h.settle(tester);
      expect(find.text('Day 2 of 7'), findsOneWidget);
      expect(find.text('Watch the pond'), findsOneWidget);

      final change = find.byKey(const Key('change-child'));
      await tester.ensureVisible(change);
      await tester.tap(change);
      await h.settle(tester);

      await tester.tap(find.byKey(const Key('child-child-b')));
      await h.settle(tester);
      expect(find.text('Day 1 of 7'), findsOneWidget);
      expect(find.text('Which word?'), findsOneWidget);
      expect(find.text('Watch the pond'), findsNothing);
    },
  );

  testWidgets(
    'access change (403) on Today offers safe return to refreshed child list',
    (tester) async {
      final h = AppHarness(signedIn: true);
      h.serverChildren.addAll([
        childJson('child-a', 'Ali'),
        childJson('child-b', 'Sara'),
      ]);
      h.http.on(
        'GET',
        '/children/child-a/today',
        (_) => const FakeResponse(403, {'detail': 'no access to this child'}),
      );

      await h.pump(tester);
      await tester.tap(find.byKey(const Key('child-child-a')));
      await h.settle(tester);

      expect(find.byKey(const Key('today-access-changed')), findsOneWidget);
      h.serverChildren.removeWhere((c) => c['id'] == 'child-a');

      await tester.tap(find.byKey(const Key('today-return-children')));
      await h.settle(tester);

      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Ali'), findsNothing);
    },
  );
}
