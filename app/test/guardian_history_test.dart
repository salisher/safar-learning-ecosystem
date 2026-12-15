import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

Map<String, dynamic> _week1ProgressJson(
  String childId,
  List<int> completedDays,
) => {
  'child_id': childId,
  'completed_day_indices': completedDays,
  'total_days': 7,
};

Map<String, dynamic> _todayJson(String childId, int dayIndex) => {
  'child_id': childId,
  'phase': 'week1',
  'day_index': dayIndex,
  'activities': ['copy_the_pattern'],
  'reoffer': <String>[],
  'finished_activities': <String>[],
  'assignments': <Object>[],
};

void main() {
  testWidgets(
    'guardian views mixed learning history, filters by time range, and retries after offline error',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      const childId = 'child-a';
      harness.serverChildren.add(childJson(childId, 'Fictional Child A'));

      harness.http.on(
        'GET',
        '/children/$childId/week1-progress',
        (_) => FakeResponse(200, _week1ProgressJson(childId, [1, 2])),
      );
      harness.http.on(
        'GET',
        '/children/$childId/today',
        (_) => FakeResponse(200, _todayJson(childId, 3)),
      );
      harness.http.on(
        'GET',
        '/children/$childId/recent-activities',
        (_) => const FakeResponse(200, <Object>[]),
      );

      var failFirst = true;
      final allItems = [
        {
          'id': 'assignment:a1',
          'activity': 'copy_the_pattern',
          'category': 'assigned_practice',
          'status': 'assigned',
          'occurred_at': '2026-12-10T09:00:00Z',
          'day_index': null,
          'due_date': '2026-12-15',
          'recheck_sequence': null,
        },
        {
          'id': 'run:r3',
          'activity': 'watch_the_pond',
          'category': 'recheck',
          'status': 'completed',
          'occurred_at': '2026-12-08T09:00:00Z',
          'day_index': null,
          'due_date': null,
          'recheck_sequence': 1,
        },
        {
          'id': 'run:r2',
          'activity': 'which_word',
          'category': 'week1',
          'status': 'skipped',
          'occurred_at': '2026-11-28T09:00:00Z',
          'day_index': 2,
          'due_date': null,
          'recheck_sequence': null,
        },
        {
          'id': 'run:r1',
          'activity': 'stars_not_clouds',
          'category': 'week1',
          'status': 'completed',
          'occurred_at': '2026-11-20T09:00:00Z',
          'day_index': 1,
          'due_date': null,
          'recheck_sequence': null,
        },
      ];

      harness.http.on('GET', '/children/$childId/learning-history', (req) {
        if (failFirst) {
          failFirst = false;
          return const FakeResponse.offline();
        }
        final days = req.query['days'];
        final filtered = switch (days) {
          7 => allItems.take(2).toList(),
          30 => const <Map<String, dynamic>>[],
          _ => allItems,
        };
        return FakeResponse(200, {
          'child_id': childId,
          'applied_days': days,
          'has_more': false,
          'week1_completed_days': [1, 2],
          'week1_total_days': 7,
          'next_practice': {
            'phase': 'week1',
            'day_index': 3,
            'recheck_sequence': null,
            'suggested_activities': ['copy_the_pattern'],
            'pending_assignments': ['copy_the_pattern'],
            'plan_modules': <String>[],
          },
          'baseline_summary': {
            'has_baseline': true,
            'latest_recheck_at': '2026-12-08T09:00:00Z',
            'dimensions_tracked': 3,
            'steady_or_growing_count': 2,
          },
          'items': filtered,
        });
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const Key('view-progress-$childId')));
      await harness.settle(tester);

      final openHistory = find.byKey(const Key('progress-open-history'));
      await tester.ensureVisible(openHistory);
      await tester.tap(openHistory);
      await harness.settle(tester);

      // Offline error state offers Try again
      expect(find.byKey(const Key('history-error')), findsOneWidget);
      await tester.tap(find.byKey(const Key('history-retry')));
      await harness.settle(tester);

      // Exact completed days and baseline summary
      expect(find.text('Completed Week 1 days: 1, 2'), findsOneWidget);
      expect(
        find.text(
          'Compared with your child’s own starting point, 2 of 3 areas are steady or growing.',
        ),
        findsOneWidget,
      );

      // Clear labels & descriptions
      expect(find.text('Assigned practice'), findsOneWidget);
      expect(find.text('Check-in 1'), findsOneWidget);
      expect(find.text('Week 1 · Day 2'), findsOneWidget);
      expect(find.text('Week 1 · Day 1'), findsOneWidget);
      expect(find.text('Assigned'), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);
      expect(find.text('Completed'), findsNWidgets(2));
      expect(
        find.text('Practised remembering and repeating a sequence of blocks.'),
        findsOneWidget,
      );

      // Order check: newest item appears above oldest item
      final topItemY = tester
          .getTopLeft(find.byKey(const ValueKey('history-item-assignment:a1')))
          .dy;
      final bottomItemY = tester
          .getTopLeft(find.byKey(const ValueKey('history-item-run:r1')))
          .dy;
      expect(topItemY, lessThan(bottomItemY));

      // Filter by Last 7 days
      await tester.tap(find.byKey(const Key('history-filter-7')));
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('history-item-assignment:a1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('history-item-run:r1')), findsNothing);
      expect(find.text('Completed Week 1 days: 1, 2'), findsOneWidget);

      // Empty filter state
      await tester.tap(find.byKey(const Key('history-filter-30')));
      await harness.settle(tester);
      expect(find.byKey(const Key('history-empty')), findsOneWidget);
    },
  );

  testWidgets('switching children never shows the previous child records', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    const childA = 'child-a';
    const childB = 'child-b';
    harness.serverChildren.addAll([
      childJson(childA, 'Fictional Child A'),
      childJson(childB, 'Fictional Child B'),
    ]);

    for (final id in [childA, childB]) {
      harness.http.on(
        'GET',
        '/children/$id/week1-progress',
        (_) => FakeResponse(
          200,
          _week1ProgressJson(id, id == childA ? [1] : [1, 2, 3]),
        ),
      );
      harness.http.on(
        'GET',
        '/children/$id/today',
        (_) => FakeResponse(200, _todayJson(id, id == childA ? 2 : 4)),
      );
      harness.http.on(
        'GET',
        '/children/$id/recent-activities',
        (_) => const FakeResponse(200, <Object>[]),
      );
    }

    harness.http.on(
      'GET',
      '/children/$childA/learning-history',
      (_) => FakeResponse(200, {
        'child_id': childA,
        'applied_days': null,
        'has_more': false,
        'week1_completed_days': [1],
        'week1_total_days': 7,
        'next_practice': {
          'phase': 'week1',
          'day_index': 2,
          'recheck_sequence': null,
          'suggested_activities': ['watch_the_pond'],
          'pending_assignments': <String>[],
          'plan_modules': <String>[],
        },
        'baseline_summary': {
          'has_baseline': false,
          'latest_recheck_at': null,
          'dimensions_tracked': 0,
          'steady_or_growing_count': null,
        },
        'items': [
          {
            'id': 'run:only-a',
            'activity': 'stars_not_clouds',
            'category': 'week1',
            'status': 'completed',
            'occurred_at': '2026-12-09T09:00:00Z',
            'day_index': 1,
            'due_date': null,
            'recheck_sequence': null,
          },
        ],
      }),
    );

    harness.http.on(
      'GET',
      '/children/$childB/learning-history',
      (_) => FakeResponse(200, {
        'child_id': childB,
        'applied_days': null,
        'has_more': false,
        'week1_completed_days': [1, 2, 3],
        'week1_total_days': 7,
        'next_practice': {
          'phase': 'week1',
          'day_index': 4,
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
        'items': [
          {
            'id': 'run:only-b',
            'activity': 'copy_the_pattern',
            'category': 'later_practice',
            'status': 'completed',
            'occurred_at': '2026-12-10T09:00:00Z',
            'day_index': null,
            'due_date': null,
            'recheck_sequence': null,
          },
        ],
      }),
    );

    await harness.pump(tester);

    // Open Child A history
    await tester.tap(find.byKey(const Key('view-progress-$childA')));
    await harness.settle(tester);
    final openHistoryA = find.byKey(const Key('progress-open-history'));
    await tester.ensureVisible(openHistoryA);
    await tester.tap(openHistoryA);
    await harness.settle(tester);
    expect(
      find.byKey(const ValueKey('history-item-run:only-a')),
      findsOneWidget,
    );
    expect(find.text('Completed Week 1 days: 1'), findsOneWidget);

    // Navigate back to Child Picker and open Child B history
    await tester.pageBack();
    await harness.settle(tester);
    final backBtn = find.byTooltip('Back');
    await tester.ensureVisible(backBtn);
    await tester.tap(backBtn);
    await harness.settle(tester);

    final progressB = find.byKey(const Key('view-progress-$childB'));
    await tester.ensureVisible(progressB);
    await tester.tap(progressB);
    await harness.settle(tester);
    final openHistoryB = find.byKey(const Key('progress-open-history'));
    await tester.ensureVisible(openHistoryB);
    await tester.tap(openHistoryB);
    await harness.settle(tester);

    expect(
      find.byKey(const ValueKey('history-item-run:only-b')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('history-item-run:only-a')), findsNothing);
    expect(find.text('Completed Week 1 days: 1, 2, 3'), findsOneWidget);
  });

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'guardian history renders cleanly at 2x text scale in ${lang.name}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final harness = AppHarness(signedIn: true);
        await harness.locale.set(lang);
        const childId = 'child-a';
        harness.serverChildren.add(childJson(childId, 'Fictional Child A'));

        harness.http.on(
          'GET',
          '/children/$childId/week1-progress',
          (_) => FakeResponse(200, _week1ProgressJson(childId, [1, 2])),
        );
        harness.http.on(
          'GET',
          '/children/$childId/today',
          (_) => FakeResponse(200, _todayJson(childId, 3)),
        );
        harness.http.on(
          'GET',
          '/children/$childId/recent-activities',
          (_) => const FakeResponse(200, <Object>[]),
        );
        harness.http.on(
          'GET',
          '/children/$childId/learning-history',
          (_) => FakeResponse(200, {
            'child_id': childId,
            'applied_days': null,
            'has_more': false,
            'week1_completed_days': [1, 2],
            'week1_total_days': 7,
            'next_practice': {
              'phase': 'plan',
              'day_index': null,
              'recheck_sequence': null,
              'suggested_activities': ['copy_the_pattern'],
              'pending_assignments': ['copy_the_pattern'],
              'plan_modules': ['focus_attention'],
            },
            'baseline_summary': {
              'has_baseline': true,
              'latest_recheck_at': null,
              'dimensions_tracked': 2,
              'steady_or_growing_count': null,
            },
            'items': [
              {
                'id': 'assignment:a1',
                'activity': 'copy_the_pattern',
                'category': 'assigned_practice',
                'status': 'assigned',
                'occurred_at': '2026-12-10T09:00:00Z',
                'day_index': null,
                'due_date': '2026-12-15',
                'recheck_sequence': null,
              },
              {
                'id': 'run:r1',
                'activity': 'stars_not_clouds',
                'category': 'week1',
                'status': 'completed',
                'occurred_at': '2026-12-08T09:00:00Z',
                'day_index': 1,
                'due_date': null,
                'recheck_sequence': null,
              },
            ],
          }),
        );

        await harness.pump(tester);
        final progressBtn = find.byKey(const Key('view-progress-$childId'));
        await tester.ensureVisible(progressBtn);
        await tester.tap(progressBtn);
        await harness.settle(tester);

        final openHistory = find.byKey(const Key('progress-open-history'));
        await tester.ensureVisible(openHistory);
        await tester.tap(openHistory);
        await harness.settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Fictional Child A'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('history-item-assignment:a1')),
          findsOneWidget,
        );
        final direction = Directionality.of(
          tester.element(find.text('Fictional Child A')),
        );
        expect(
          direction,
          lang == AppLanguage.urdu ? TextDirection.rtl : TextDirection.ltr,
        );
      },
    );
  }
}
