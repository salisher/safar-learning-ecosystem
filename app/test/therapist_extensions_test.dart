import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  testWidgets('therapist manually rates a Speak This Line recording', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    harness.http.on(
      'GET',
      '/auth/me',
      (_) => FakeResponse(200, {
        ...meJson,
        'id': 'therapist-1',
        'role': 'therapist',
      }),
    );
    harness.http.on(
      'GET',
      '/me/children',
      (_) => FakeResponse(200, [childJson('child-1', 'Demo Bilal')]),
    );
    harness.http.on(
      'GET',
      '/children/child-1/practice-review',
      (_) => const FakeResponse(200, {
        'baseline': <Object>[],
        'latest_recheck_at': null,
        'latest_recheck': <Object>[],
        'plan_history': <Object>[],
      }),
    );
    String? rating;
    harness.http.on(
      'GET',
      '/children/child-1/speech/reviews',
      (_) => FakeResponse(200, [
        {
          'media_id': 'clip-1',
          'prompt': 'The sun is bright today.',
          'prompt_locale': 'en',
          'day_index': 4,
          'rating': rating,
        },
      ]),
    );
    harness.http.on('PUT', '/children/child-1/speech/clip-1/rating', (request) {
      rating = (request.data as Map<String, dynamic>)['rating'] as String;
      return const FakeResponse(204);
    });
    await harness.pump(tester);
    await tester.tap(find.byKey(const ValueKey('staff-child-child-1')));
    await harness.settle(tester);
    await tester.tap(find.byKey(const Key('therapist-tab-speech')));
    await harness.settle(tester);
    expect(find.text('The sun is bright today.'), findsOneWidget);
    final rate = find.text('Rate recording');
    await tester.ensureVisible(rate);
    await tester.tap(rate);
    await harness.settle(tester);
    await tester.tap(find.text('Whole line heard'));
    await harness.settle(tester);
    expect(rating, 'whole_line');
    expect(find.text('Whole line heard'), findsOneWidget);
  });

  testWidgets(
    'therapist creates, reviews, and reopens a practice goal with history intact',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'therapist-1',
          'role': 'therapist',
          'name': 'Demo Therapist',
        }),
      );
      harness.http.on(
        'GET',
        '/me/children',
        (_) => FakeResponse(200, [childJson('child-1', 'Demo Bilal')]),
      );
      harness.http.on(
        'GET',
        '/children/child-1/practice-review',
        (_) => const FakeResponse(200, {
          'baseline': <Object>[],
          'latest_recheck_at': null,
          'latest_recheck': <Object>[],
          'plan_history': <Object>[],
        }),
      );

      final goals = <Map<String, dynamic>>[];
      harness.http.on(
        'GET',
        '/children/child-1/practice-goals',
        (_) => FakeResponse(200, goals),
      );
      harness.http.on('POST', '/children/child-1/practice-goals', (req) {
        final body = req.data as Map<String, dynamic>;
        final created = {
          'id': 'goal-1',
          'child_id': 'child-1',
          'title': body['title'],
          'suggested_activity': body['suggested_activity'],
          'follow_up_date': '2026-12-22',
          'status': 'open',
          'is_follow_up_due': false,
          'created_by': 'therapist-1',
          'created_by_name': 'Demo Therapist',
          'updated_by': 'therapist-1',
          'updated_by_name': 'Demo Therapist',
          'reviewed_at': null,
          'created_at': '2026-12-14T10:00:00Z',
          'updated_at': '2026-12-14T10:00:00Z',
          'history': [
            {
              'id': 'ev-1',
              'action': 'created',
              'actor_user_id': 'therapist-1',
              'actor_name': 'Demo Therapist',
              'note': body['note'],
              'follow_up_date': '2026-12-22',
              'suggested_activity': body['suggested_activity'],
              'created_at': '2026-12-14T10:00:00Z',
            },
          ],
        };
        goals.insert(0, created);
        return FakeResponse(201, created);
      });
      harness.http.on('PATCH', '/children/child-1/practice-goals/goal-1', (
        req,
      ) {
        final status = (req.data as Map<String, dynamic>)['status'] as String;
        final row = goals.first;
        row['status'] = status;
        final history = List<Map<String, dynamic>>.from(
          row['history'] as List<dynamic>,
        );
        history.insert(0, {
          'id': 'ev-${history.length + 1}',
          'action': status == 'reviewed' ? 'reviewed' : 'reopened',
          'actor_user_id': 'therapist-1',
          'actor_name': 'Demo Therapist',
          'note': null,
          'follow_up_date': '2026-12-22',
          'suggested_activity': row['suggested_activity'],
          'created_at': '2026-12-14T10:15:00Z',
        });
        row['history'] = history;
        return FakeResponse(200, row);
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const ValueKey('staff-child-child-1')));
      await harness.settle(tester);

      await tester.tap(find.byKey(const Key('therapist-tab-goals')));
      await harness.settle(tester);
      expect(find.byKey(const Key('goals-empty')), findsOneWidget);

      // Add a goal — blank title blocked first
      await tester.tap(find.byKey(const Key('therapist-add-goal')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('goal-submit')));
      await harness.settle(tester);
      expect(find.text('Write a learning goal before saving.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('goal-title-field')),
        'Practise repeating short block patterns twice a week',
      );
      await tester.tap(find.byKey(const Key('goal-submit')));
      await harness.settle(tester);

      expect(
        find.byKey(const ValueKey('practice-goal-goal-1')),
        findsOneWidget,
      );
      expect(find.textContaining('Demo Therapist'), findsOneWidget);

      // Mark reviewed, then reopen
      final reviewBtn = find.byKey(const ValueKey('goal-review-goal-1'));
      await tester.ensureVisible(reviewBtn);
      await tester.tap(reviewBtn);
      await harness.settle(tester);

      final reopenBtn = find.byKey(const ValueKey('goal-reopen-goal-1'));
      expect(reopenBtn, findsOneWidget);
      await tester.ensureVisible(reopenBtn);
      await tester.tap(reopenBtn);
      await harness.settle(tester);
      expect(find.byKey(const ValueKey('goal-review-goal-1')), findsOneWidget);

      // Open goal history dialog
      final histBtn = find.byKey(const ValueKey('goal-history-goal-1'));
      await tester.ensureVisible(histBtn);
      await tester.tap(histBtn);
      await harness.settle(tester);
      expect(find.text('Goal history'), findsOneWidget);
      expect(find.text('Goal reopened'), findsOneWidget);
      expect(find.text('Marked reviewed'), findsOneWidget);
      expect(find.text('Goal created'), findsOneWidget);
    },
  );

  testWidgets(
    'therapist drafts a practice note, previews it, and shares it with guardian',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'therapist-1',
          'role': 'therapist',
          'name': 'Demo Therapist',
        }),
      );
      harness.http.on(
        'GET',
        '/me/children',
        (_) => FakeResponse(200, [childJson('child-1', 'Demo Bilal')]),
      );
      harness.http.on(
        'GET',
        '/children/child-1/practice-review',
        (_) => const FakeResponse(200, {
          'baseline': <Object>[],
          'latest_recheck_at': null,
          'latest_recheck': <Object>[],
          'plan_history': <Object>[],
        }),
      );

      final notes = <Map<String, dynamic>>[];
      harness.http.on(
        'GET',
        '/children/child-1/practice-notes',
        (_) => FakeResponse(200, notes),
      );
      harness.http.on('POST', '/children/child-1/practice-notes', (req) {
        final body = req.data as Map<String, dynamic>;
        final created = {
          'id': 'note-1',
          'child_id': 'child-1',
          'activity': body['activity'],
          'what_helped': body['what_helped'],
          'try_next': body['try_next'],
          'status': 'draft',
          'author_user_id': 'therapist-1',
          'author_name': 'Demo Therapist',
          'shared_by': null,
          'shared_by_name': null,
          'shared_at': null,
          'created_at': '2026-12-14T10:00:00Z',
          'updated_at': '2026-12-14T10:00:00Z',
          'history': <Object>[],
        };
        notes.insert(0, created);
        return FakeResponse(201, created);
      });
      harness.http.on('POST', '/children/child-1/practice-notes/note-1/share', (
        _,
      ) {
        final row = notes.first;
        row['status'] = 'shared';
        row['shared_by'] = 'therapist-1';
        row['shared_by_name'] = 'Demo Therapist';
        row['shared_at'] = '2026-12-14T10:10:00Z';
        return FakeResponse(200, row);
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const ValueKey('staff-child-child-1')));
      await harness.settle(tester);

      await tester.tap(find.byKey(const Key('therapist-tab-notes')));
      await harness.settle(tester);

      await tester.tap(find.byKey(const Key('therapist-new-note')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('note-save-draft')));
      await harness.settle(tester);
      expect(
        find.text('Fill in both What helped and What to try next.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('note-helped-field')),
        'Short breaks between rounds kept focus steady.',
      );
      await tester.enterText(
        find.byKey(const Key('note-next-field')),
        'Try one short game in a calm space before reading time.',
      );
      await tester.tap(find.byKey(const Key('note-save-draft')));
      await harness.settle(tester);

      expect(find.text('Draft (private)'), findsOneWidget);
      final shareBtn = find.byKey(const ValueKey('note-preview-share-note-1'));
      await tester.ensureVisible(shareBtn);
      await tester.tap(shareBtn);
      await harness.settle(tester);

      expect(find.text('Guardian preview'), findsOneWidget);
      await tester.tap(find.byKey(const Key('note-confirm-share')));
      await harness.settle(tester);

      expect(find.text('Shared with guardian'), findsOneWidget);
      expect(shareBtn, findsNothing);

      final sharedFilter = find.byKey(const Key('notes-filter-shared'));
      await tester.ensureVisible(sharedFilter);
      await tester.tap(sharedFilter);
      await harness.settle(tester);
      final back = find.byType(BackButton);
      await tester.ensureVisible(back);
      await tester.tap(back);
      await harness.settle(tester);
      harness.http.requests.clear();
      await tester.tap(find.byKey(const Key('staff-child-child-1')));
      await harness.settle(tester);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('therapist-tab-notes')))
            .selected,
        isTrue,
      );
      expect(tester.widget<ChoiceChip>(sharedFilter).selected, isTrue);
      final notesRequest = harness.http.requests.singleWhere(
        (item) => item.path == '/children/child-1/practice-notes',
      );
      expect(notesRequest.query['status'], 'shared');
    },
  );

  testWidgets('guardian sees shared practice notes inside learning history', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    const childId = 'child-1';
    harness.serverChildren.add(childJson(childId, 'Demo Bilal'));
    harness.http.on(
      'GET',
      '/children/$childId/week1-progress',
      (_) => const FakeResponse(200, {
        'child_id': childId,
        'completed_day_indices': [1, 2],
        'total_days': 7,
      }),
    );
    harness.http.on(
      'GET',
      '/children/$childId/today',
      (_) => const FakeResponse(200, {
        'child_id': childId,
        'phase': 'week1',
        'day_index': 3,
        'activities': ['copy_the_pattern'],
        'reoffer': <String>[],
        'finished_activities': <String>[],
        'assignments': <Object>[],
      }),
    );
    harness.http.on(
      'GET',
      '/children/$childId/recent-activities',
      (_) => const FakeResponse(200, <Object>[]),
    );
    harness.http.on(
      'GET',
      '/children/$childId/learning-history',
      (_) => const FakeResponse(200, {
        'child_id': childId,
        'applied_days': null,
        'has_more': false,
        'week1_completed_days': [1, 2],
        'week1_total_days': 7,
        'next_practice': {
          'phase': 'week1',
          'day_index': 3,
          'recheck_sequence': null,
          'suggested_activities': ['copy_the_pattern'],
          'pending_assignments': <String>[],
          'plan_modules': <String>[],
        },
        'baseline_summary': {
          'has_baseline': false,
          'latest_recheck_at': null,
          'dimensions_tracked': 0,
          'steady_or_growing_count': null,
        },
        'items': <Object>[],
        'shared_notes': [
          {
            'id': 'note-shared-1',
            'child_id': childId,
            'activity': 'copy_the_pattern',
            'what_helped': 'Counting the lit blocks softly aloud.',
            'try_next': 'Try one calm round together after dinner.',
            'author_name': 'Demo Therapist',
            'shared_at': '2026-12-14T10:10:00Z',
          },
        ],
      }),
    );

    await harness.pump(tester);
    await tester.tap(find.byKey(const Key('view-progress-$childId')));
    await harness.settle(tester);

    final openHistory = find.byKey(const Key('progress-open-history'));
    await tester.ensureVisible(openHistory);
    await tester.tap(openHistory);
    await harness.settle(tester);

    expect(
      find.byKey(const Key('guardian-shared-notes-section')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('guardian-shared-note-note-shared-1')),
      findsOneWidget,
    );
    expect(find.text('Counting the lit blocks softly aloud.'), findsOneWidget);
    expect(
      find.text('Try one calm round together after dinner.'),
      findsOneWidget,
    );
  });

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'therapist goals and notes render cleanly at 2x text scale in ${lang.name}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final harness = AppHarness(signedIn: true);
        await harness.locale.set(lang);
        harness.http.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {
            ...meJson,
            'id': 'therapist-1',
            'role': 'therapist',
            'name': 'Demo Therapist',
          }),
        );
        harness.http.on(
          'GET',
          '/me/children',
          (_) => FakeResponse(200, [childJson('child-1', 'Demo Bilal')]),
        );
        harness.http.on(
          'GET',
          '/children/child-1/practice-review',
          (_) => const FakeResponse(200, {
            'baseline': <Object>[],
            'latest_recheck_at': null,
            'latest_recheck': <Object>[],
            'plan_history': <Object>[],
          }),
        );
        harness.http.on(
          'GET',
          '/children/child-1/practice-goals',
          (_) => const FakeResponse(200, [
            {
              'id': 'goal-1',
              'child_id': 'child-1',
              'title': 'Calm pattern practice',
              'suggested_activity': 'copy_the_pattern',
              'follow_up_date': '2026-12-22',
              'status': 'open',
              'is_follow_up_due': false,
              'created_by': 'therapist-1',
              'created_by_name': 'Demo Therapist',
              'updated_by': 'therapist-1',
              'updated_by_name': 'Demo Therapist',
              'reviewed_at': null,
              'created_at': '2026-12-14T10:00:00Z',
              'updated_at': '2026-12-14T10:00:00Z',
              'history': <Object>[],
            },
          ]),
        );
        harness.http.on(
          'GET',
          '/children/child-1/practice-notes',
          (_) => const FakeResponse(200, [
            {
              'id': 'note-1',
              'child_id': 'child-1',
              'activity': 'copy_the_pattern',
              'what_helped': 'Quiet room',
              'try_next': 'One round before dinner',
              'status': 'draft',
              'author_user_id': 'therapist-1',
              'author_name': 'Demo Therapist',
              'shared_by': null,
              'shared_by_name': null,
              'shared_at': null,
              'created_at': '2026-12-14T10:00:00Z',
              'updated_at': '2026-12-14T10:00:00Z',
              'history': <Object>[],
            },
          ]),
        );

        await harness.pump(tester);
        final expectedDir = lang == AppLanguage.urdu
            ? TextDirection.rtl
            : TextDirection.ltr;

        await tester.tap(find.byKey(const ValueKey('staff-child-child-1')));
        await harness.settle(tester);

        final goalsTab = find.byKey(const Key('therapist-tab-goals'));
        await tester.ensureVisible(goalsTab);
        await tester.tap(goalsTab);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Calm pattern practice'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.text('Calm pattern practice'))),
          expectedDir,
        );

        final notesTab = find.byKey(const Key('therapist-tab-notes'));
        await tester.ensureVisible(notesTab);
        await tester.tap(notesTab);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Quiet room'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.text('Quiet room'))),
          expectedDir,
        );
      },
    );
  }
}
