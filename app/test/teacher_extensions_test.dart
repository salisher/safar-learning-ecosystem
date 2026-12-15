import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  testWidgets('teacher calendar restores the last filter on reentry', (
    tester,
  ) async {
    final harness = AppHarness(signedIn: true);
    harness.http
      ..on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
      )
      ..on('GET', '/classes', (_) => const FakeResponse(200, []))
      ..on('GET', '/teacher/assignments', (_) => const FakeResponse(200, []));
    await harness.pump(tester);

    final calendar = find.byKey(const Key('teacher-open-calendar'));
    await tester.tap(calendar);
    await harness.settle(tester);
    final pastDue = find.byKey(const Key('calendar-bucket-past_due'));
    await tester.tap(pastDue);
    await harness.settle(tester);
    await tester.tap(find.byType(BackButton));
    await harness.settle(tester);

    harness.http.requests.clear();
    await tester.tap(calendar);
    await harness.settle(tester);
    expect(tester.widget<ChoiceChip>(pastDue).selected, isTrue);
    final request = harness.http.requests.singleWhere(
      (item) => item.path == '/teacher/assignments',
    );
    expect(request.query['bucket'], 'past_due');
  });

  testWidgets(
    'teacher filters calendar, reschedules and cancels assignments, and sees API revocation reason',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'teacher-1',
          'role': 'teacher',
          'name': 'Demo Teacher',
        }),
      );
      harness.http.on(
        'GET',
        '/me/children',
        (_) => const FakeResponse(200, []),
      );

      final items = <Map<String, dynamic>>[
        {
          'id': 'a1',
          'child_id': 'c1',
          'child_name': 'Demo Ayaan',
          'class_id': 'cls-1',
          'class_name': 'Morning Group',
          'activity': 'copy_the_pattern',
          'activity_version': '1.0.0',
          'content_version': '2026.12.1',
          'due_date': '2026-12-08',
          'status': 'assigned',
          'is_past_due': true,
          'completed_at': null,
          'cancelled_at': null,
          'created_at': '2026-12-05T09:00:00Z',
          'updated_at': null,
          'can_modify': true,
          'unavailable_reason': null,
          'history': <Object>[],
        },
        {
          'id': 'a2',
          'child_id': 'c2',
          'child_name': 'Demo Zoya',
          'class_id': 'cls-1',
          'class_name': 'Morning Group',
          'activity': 'which_word',
          'activity_version': '1.0.0',
          'content_version': '2026.12.1',
          'due_date': '2026-12-20',
          'status': 'assigned',
          'is_past_due': false,
          'completed_at': null,
          'cancelled_at': null,
          'created_at': '2026-12-06T09:00:00Z',
          'updated_at': null,
          'can_modify': true,
          'unavailable_reason': null,
          'history': <Object>[],
        },
      ];
      var revokedA1 = false;

      harness.http.on('GET', '/classes', (_) => const FakeResponse(200, []));
      harness.http.on('GET', '/teacher/assignments', (req) {
        final bucket = req.query['bucket'] as String? ?? 'all';
        final filtered = [
          for (final item in items)
            if ((bucket == 'all' && item['status'] != 'cancelled') ||
                (bucket == 'upcoming' &&
                    item['status'] == 'assigned' &&
                    item['is_past_due'] == false) ||
                (bucket == 'past_due' && item['is_past_due'] == true) ||
                (bucket == 'completed' && item['status'] == 'completed') ||
                (bucket == 'cancelled' && item['status'] == 'cancelled'))
              item,
        ];
        return FakeResponse(200, filtered);
      });

      harness.http.on('PATCH', '/teacher/assignments/a1', (req) {
        if (revokedA1) {
          return const FakeResponse(403, {
            'detail': 'Teacher access to this child has been revoked.',
          });
        }
        final row = items.firstWhere((e) => e['id'] == 'a1');
        row['due_date'] = '2026-12-24';
        row['is_past_due'] = false;
        row['history'] = [
          {
            'id': 'ev-1',
            'action': 'rescheduled',
            'previous_due_date': '2026-12-08',
            'new_due_date': '2026-12-24',
            'reason': (req.data as Map<String, dynamic>)['reason'],
            'created_at': '2026-12-11T10:00:00Z',
          },
        ];
        return FakeResponse(200, row);
      });

      harness.http.on('POST', '/teacher/assignments/a2/cancel', (req) {
        final row = items.firstWhere((e) => e['id'] == 'a2');
        row['status'] = 'cancelled';
        row['can_modify'] = false;
        row['cancelled_at'] = '2026-12-11T10:05:00Z';
        row['unavailable_reason'] =
            'This assignment was cancelled and cannot be changed.';
        row['history'] = [
          {
            'id': 'ev-2',
            'action': 'cancelled',
            'previous_due_date': '2026-12-20',
            'new_due_date': null,
            'reason': (req.data as Map<String, dynamic>)['reason'],
            'created_at': '2026-12-11T10:05:00Z',
          },
        ];
        return FakeResponse(200, row);
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const Key('teacher-open-calendar')));
      await harness.settle(tester);

      // Filter by Past due
      await tester.tap(find.byKey(const ValueKey('calendar-bucket-past_due')));
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('calendar-assignment-a1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('calendar-assignment-a2')),
        findsNothing,
      );

      // Reschedule a1
      await tester.ensureVisible(
        find.byKey(const ValueKey('calendar-reschedule-a1')),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-reschedule-a1')));
      await harness.settle(tester);
      await tester.enterText(
        find.byKey(const Key('reschedule-note')),
        'Moved to next week',
      );
      await tester.tap(find.byKey(const Key('reschedule-submit')));
      await harness.settle(tester);

      // Past due is now empty; switch to Upcoming and confirm update history badge
      expect(find.byKey(const Key('calendar-empty')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('calendar-bucket-upcoming')));
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('calendar-assignment-a1')),
        findsOneWidget,
      );
      expect(find.text('1 update recorded'), findsOneWidget);

      // Cancel a2 and verify it leaves Upcoming and appears under Cancelled
      final cancelA2 = find.byKey(const ValueKey('calendar-cancel-a2'));
      await tester.ensureVisible(cancelA2);
      await tester.tap(cancelA2);
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('cancel-assignment-confirm')));
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('calendar-assignment-a2')),
        findsNothing,
      );

      final cancelledChip = find.byKey(
        const ValueKey('calendar-bucket-cancelled'),
      );
      await tester.ensureVisible(cancelledChip);
      await tester.tap(cancelledChip);
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('calendar-assignment-a2')),
        findsOneWidget,
      );
      expect(
        find.text('This assignment was cancelled and cannot be changed.'),
        findsOneWidget,
      );

      // Revocation returns 403 and displays the exact API reason banner
      revokedA1 = true;
      final upcomingChip = find.byKey(
        const ValueKey('calendar-bucket-upcoming'),
      );
      await tester.ensureVisible(upcomingChip);
      await tester.tap(upcomingChip);
      await harness.settle(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('calendar-reschedule-a1')),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-reschedule-a1')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('reschedule-submit')));
      await harness.settle(tester);
      expect(find.byKey(const Key('calendar-action-error')), findsOneWidget);
      expect(
        find.text('Teacher access to this child has been revoked.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'teacher views class practice coverage (2 of 3) and sees updated totals on refresh after revocation',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'teacher-1',
          'role': 'teacher',
          'name': 'Demo Teacher',
        }),
      );
      harness.http.on(
        'GET',
        '/me/children',
        (_) => const FakeResponse(200, []),
      );
      harness.http.on(
        'GET',
        '/classes',
        (_) => const FakeResponse(200, [
          {
            'id': 'cls-1',
            'name': 'Grade 3 Morning',
            'created_at': '2026-12-01T09:00:00Z',
            'eligible_count': 2,
            'unavailable_count': 0,
          },
        ]),
      );

      var revoked = false;
      harness.http.on('GET', '/teacher/practice-coverage', (_) {
        if (!revoked) {
          return const FakeResponse(200, {
            'assigned_total': 3,
            'completed_total': 2,
            'pending_total': 1,
            'past_due_total': 1,
            'by_game': [
              {
                'activity': 'copy_the_pattern',
                'assigned_count': 2,
                'completed_count': 2,
                'pending_count': 0,
              },
              {
                'activity': 'which_word',
                'assigned_count': 1,
                'completed_count': 0,
                'pending_count': 1,
              },
            ],
            'follow_ups': [
              {
                'assignment_id': 'a3',
                'child_id': 'c1',
                'child_name': 'Demo Ayaan',
                'class_id': 'cls-1',
                'class_name': 'Grade 3 Morning',
                'activity': 'which_word',
                'due_date': '2026-12-09',
                'is_past_due': true,
                'created_at': '2026-12-05T09:00:00Z',
              },
            ],
          });
        }
        return const FakeResponse(200, {
          'assigned_total': 2,
          'completed_total': 1,
          'pending_total': 1,
          'past_due_total': 1,
          'by_game': [
            {
              'activity': 'copy_the_pattern',
              'assigned_count': 1,
              'completed_count': 1,
              'pending_count': 0,
            },
            {
              'activity': 'which_word',
              'assigned_count': 1,
              'completed_count': 0,
              'pending_count': 1,
            },
          ],
          'follow_ups': [
            {
              'assignment_id': 'a3',
              'child_id': 'c1',
              'child_name': 'Demo Ayaan',
              'class_id': 'cls-1',
              'class_name': 'Grade 3 Morning',
              'activity': 'which_word',
              'due_date': '2026-12-09',
              'is_past_due': true,
              'created_at': '2026-12-05T09:00:00Z',
            },
          ],
        });
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const Key('teacher-open-coverage')));
      await harness.settle(tester);

      expect(find.byKey(const Key('coverage-summary-card')), findsOneWidget);
      expect(find.text('2 of 3 completed'), findsOneWidget);
      expect(find.text('1 pending'), findsOneWidget);
      expect(find.text('1 past due'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('coverage-followup-a3')),
        findsOneWidget,
      );

      // Refresh after a learner's access is revoked
      revoked = true;
      final refreshBtn = find.text('Refresh');
      await tester.ensureVisible(refreshBtn);
      await tester.tap(refreshBtn);
      await harness.settle(tester);
      expect(find.text('1 of 2 completed'), findsOneWidget);
    },
  );

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'teacher calendar and coverage screens render cleanly at 2x text scale in ${lang.name}',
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
            'id': 'teacher-1',
            'role': 'teacher',
            'name': 'Demo Teacher',
          }),
        );
        harness.http.on(
          'GET',
          '/me/children',
          (_) => const FakeResponse(200, []),
        );
        harness.http.on('GET', '/classes', (_) => const FakeResponse(200, []));
        harness.http.on(
          'GET',
          '/teacher/assignments',
          (_) => const FakeResponse(200, [
            {
              'id': 'a1',
              'child_id': 'c1',
              'child_name': 'Demo Ayaan',
              'class_id': null,
              'class_name': null,
              'activity': 'copy_the_pattern',
              'activity_version': '1.0.0',
              'content_version': '2026.12.1',
              'due_date': '2026-12-20',
              'status': 'assigned',
              'is_past_due': false,
              'completed_at': null,
              'cancelled_at': null,
              'created_at': '2026-12-10T09:00:00Z',
              'updated_at': null,
              'can_modify': true,
              'unavailable_reason': null,
              'history': <Object>[],
            },
          ]),
        );
        harness.http.on(
          'GET',
          '/teacher/practice-coverage',
          (_) => const FakeResponse(200, {
            'assigned_total': 2,
            'completed_total': 1,
            'pending_total': 1,
            'past_due_total': 0,
            'by_game': [
              {
                'activity': 'copy_the_pattern',
                'assigned_count': 2,
                'completed_count': 1,
                'pending_count': 1,
              },
            ],
            'follow_ups': [
              {
                'assignment_id': 'a1',
                'child_id': 'c1',
                'child_name': 'Demo Ayaan',
                'class_id': null,
                'class_name': null,
                'activity': 'copy_the_pattern',
                'due_date': '2026-12-20',
                'is_past_due': false,
                'created_at': '2026-12-10T09:00:00Z',
              },
            ],
          }),
        );

        await harness.pump(tester);
        final expectedDir = lang == AppLanguage.urdu
            ? TextDirection.rtl
            : TextDirection.ltr;

        // Open Calendar & follow-ups
        final calBtn = find.byKey(const Key('teacher-open-calendar'));
        await tester.ensureVisible(calBtn);
        await tester.tap(calBtn);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Demo Ayaan'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.text('Demo Ayaan'))),
          expectedDir,
        );

        // Go back and open Practice coverage
        final backBtn = find.byType(BackButton);
        await tester.ensureVisible(backBtn);
        await tester.tap(backBtn);
        await harness.settle(tester);
        final covBtn = find.byKey(const Key('teacher-open-coverage'));
        await tester.ensureVisible(covBtn);
        await tester.tap(covBtn);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('coverage-summary-card')), findsOneWidget);
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('coverage-summary-card'))),
          ),
          expectedDir,
        );
      },
    );
  }
}
