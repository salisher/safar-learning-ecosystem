import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

Map<String, dynamic> _manifestJson(String activity, String version) => {
  'activity': activity,
  'activity_version': version,
  'content_version': '2026.12.1',
  'availability': 'playable',
  'review_status': 'provisional_pending_content_review',
  'locales': ['en', 'ur', 'ur_Latn'],
  'timing': <String, dynamic>{},
  'assets': <String, dynamic>{},
  'trial_schema': <String, dynamic>{},
};

void main() {
  testWidgets(
    'teacher creates a class, adds two learners, and retries group assignment with the same idempotency key',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      final childA = childJson('child-a', 'Fictional Learner A');
      final childB = childJson('child-b', 'Fictional Learner B');
      harness.serverChildren.addAll([childA, childB]);

      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
      );
      harness.http.on(
        'GET',
        '/practice-games',
        (_) => FakeResponse(200, [
          _manifestJson('stars_not_clouds', '2.0.0'),
          _manifestJson('copy_the_pattern', '1.0.0'),
        ]),
      );

      final classes = <Map<String, dynamic>>[];
      final members = <Map<String, dynamic>>[];
      final assignmentsByChild = <String, List<Map<String, dynamic>>>{
        'child-a': [],
        'child-b': [],
      };
      final seenIdempotencyKeys = <String, Map<String, dynamic>>{};
      var failFirstAssign = true;

      Map<String, dynamic> classSummaryJson() => {
        'id': 'class-1',
        'name': 'Grade 2 Morning',
        'created_at': '2026-12-10T09:00:00Z',
        'eligible_count': members.length,
        'unavailable_count': 0,
      };

      harness.http.on(
        'GET',
        '/classes',
        (_) => FakeResponse(
          200,
          classes.isEmpty ? <Object>[] : [classSummaryJson()],
        ),
      );
      harness.http.on('POST', '/classes', (req) {
        final body = req.data as Map<String, dynamic>;
        final created = {
          'id': 'class-1',
          'name': body['name'],
          'created_at': '2026-12-10T09:00:00Z',
          'eligible_count': 0,
          'unavailable_count': 0,
        };
        classes
          ..clear()
          ..add(created);
        return FakeResponse(201, created);
      });
      harness.http.on('GET', '/classes/class-1', (_) {
        return FakeResponse(200, {
          'id': 'class-1',
          'name': 'Grade 2 Morning',
          'created_at': '2026-12-10T09:00:00Z',
          'members': [
            for (final m in members)
              {
                ...m,
                'assignments': assignmentsByChild[m['child_id']] ?? const [],
              },
          ],
        });
      });
      harness.http.on('POST', '/classes/class-1/members', (req) {
        final childId =
            (req.data as Map<String, dynamic>)['child_id'] as String;
        final name = childId == 'child-a'
            ? 'Fictional Learner A'
            : 'Fictional Learner B';
        final member = {
          'id': 'member-$childId',
          'access_available': true,
          'unavailable_reason': null,
          'child_id': childId,
          'child_name': name,
          'age_band': '6-8',
          'avatar': null,
          'assignments': <Object>[],
        };
        members.add(member);
        return FakeResponse(201, member);
      });
      harness.http.on('POST', '/classes/class-1/assignments', (req) {
        if (failFirstAssign) {
          failFirstAssign = false;
          return const FakeResponse.offline();
        }
        final key = req.headers['Idempotency-Key'] as String;
        final existing = seenIdempotencyKeys[key];
        if (existing != null) {
          return FakeResponse(201, {
            ...existing,
            'created_count': 0,
            'replayed': true,
          });
        }
        final body = req.data as Map<String, dynamic>;
        final activity = body['activity'] as String;
        final childIds = (body['child_ids'] as List).cast<String>();
        final items = <Map<String, dynamic>>[];
        for (final childId in childIds) {
          final assignment = {
            'id': 'asgn-$childId',
            'activity': activity,
            'due_date': body['due_date'],
            'created_at': '2026-12-10T09:10:00Z',
            'completed': false,
            'completed_at': null,
          };
          assignmentsByChild[childId]!.add(assignment);
          items.add({'child_id': childId, 'assignment': assignment});
        }
        final response = {
          'class_id': 'class-1',
          'activity': activity,
          'created_count': items.length,
          'replayed': false,
          'assignments': items,
        };
        seenIdempotencyKeys[key] = response;
        return FakeResponse(201, response);
      });

      await harness.pump(tester);

      // Existing individual shared learner list still shows on Teacher dashboard.
      expect(find.text('Fictional Learner A'), findsOneWidget);
      expect(find.byKey(const Key('teacher-open-classes')), findsOneWidget);

      await tester.tap(find.byKey(const Key('teacher-open-classes')));
      await harness.settle(tester);
      expect(find.text('Classes'), findsOneWidget);

      // Create class
      await tester.tap(find.byKey(const Key('teacher-create-class')));
      await harness.settle(tester);
      await tester.enterText(
        find.byKey(const Key('create-class-name')),
        'Grade 2 Morning',
      );
      await tester.tap(find.byKey(const Key('create-class-submit')));
      await harness.settle(tester);
      expect(find.text('Grade 2 Morning'), findsOneWidget);

      // Add Learner A and Learner B
      for (final id in ['child-a', 'child-b']) {
        await tester.tap(find.byKey(const Key('class-add-learner')));
        await harness.settle(tester);
        await tester.tap(find.byKey(ValueKey('add-learner-option-$id')));
        await harness.settle(tester);
        await tester.tap(find.byKey(const Key('add-learner-submit')));
        await harness.settle(tester);
      }
      expect(find.text('Fictional Learner A'), findsOneWidget);
      expect(find.text('Fictional Learner B'), findsOneWidget);

      // Open group assign dialog and choose Copy the pattern
      await tester.tap(find.byKey(const Key('class-assign-group')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('group-assign-game')));
      await harness.settle(tester);
      await tester.tap(find.text('Copy the pattern').last);
      await harness.settle(tester);

      // First submit hits simulated offline error — dialog stays open for retry
      await tester.tap(find.byKey(const Key('group-assign-submit')));
      await harness.settle(tester);
      expect(
        find.text(
          "Can't reach Safar right now. Please check the internet and try again.",
        ),
        findsOneWidget,
      );

      // Retry without changing inputs: must send the exact same Idempotency-Key
      await tester.tap(find.byKey(const Key('group-assign-submit')));
      await harness.settle(tester);

      final assignRequests = harness.http.requests
          .where(
            (r) =>
                r.method == 'POST' && r.path == '/classes/class-1/assignments',
          )
          .toList();
      expect(assignRequests, hasLength(2));
      final firstKey = assignRequests[0].headers['Idempotency-Key'] as String?;
      final secondKey = assignRequests[1].headers['Idempotency-Key'] as String?;
      expect(firstKey, isNotNull);
      expect(firstKey, isNotEmpty);
      expect(secondKey, equals(firstKey));

      // Each eligible learner received exactly one Copy the pattern assignment.
      expect(assignmentsByChild['child-a'], hasLength(1));
      expect(assignmentsByChild['child-b'], hasLength(1));
      expect(find.text('Assignments saved: 2'), findsOneWidget);
      expect(find.text('Copy the pattern'), findsNWidgets(2));
      expect(find.text('Ready to play'), findsNWidgets(2));

      await tester.tap(find.byType(BackButton));
      await harness.settle(tester);
      await tester.tap(find.byType(BackButton));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('teacher-open-classes')));
      await harness.settle(tester);
      final remembered = tester.widget<ListTile>(
        find.byKey(const Key('teacher-class-class-1')),
      );
      expect((remembered.subtitle! as Text).data, contains('Last opened'));
    },
  );

  testWidgets(
    'unavailable learner is masked without private details and can be removed',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.serverChildren.add(childJson('child-a', 'Fictional Learner A'));
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
      );
      harness.http.on(
        'GET',
        '/practice-games',
        (_) => FakeResponse(200, [_manifestJson('copy_the_pattern', '1.0.0')]),
      );

      var hasUnavailable = true;
      harness.http.on(
        'GET',
        '/classes',
        (_) => FakeResponse(200, [
          {
            'id': 'class-1',
            'name': 'Room 4',
            'created_at': '2026-12-10T09:00:00Z',
            'eligible_count': 1,
            'unavailable_count': hasUnavailable ? 1 : 0,
          },
        ]),
      );
      harness.http.on('GET', '/classes/class-1', (_) {
        return FakeResponse(200, {
          'id': 'class-1',
          'name': 'Room 4',
          'created_at': '2026-12-10T09:00:00Z',
          'members': [
            {
              'id': 'member-a',
              'access_available': true,
              'unavailable_reason': null,
              'child_id': 'child-a',
              'child_name': 'Fictional Learner A',
              'age_band': '5-7',
              'avatar': null,
              'assignments': <Object>[],
            },
            if (hasUnavailable)
              {
                'id': 'member-revoked',
                'access_available': false,
                'unavailable_reason': 'access_unavailable',
                'child_id': null,
                'child_name': null,
                'age_band': null,
                'avatar': null,
                'assignments': <Object>[],
              },
          ],
        });
      });
      harness.http.on('DELETE', '/classes/class-1/members/member-revoked', (_) {
        hasUnavailable = false;
        return const FakeResponse(204, '');
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const Key('teacher-open-classes')));
      await harness.settle(tester);
      expect(find.text('Active learners: 1 · Unavailable: 1'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('teacher-class-class-1')));
      await harness.settle(tester);

      expect(find.text('Fictional Learner A'), findsOneWidget);
      expect(find.text('Learner access unavailable'), findsOneWidget);
      expect(
        find.text(
          'Sharing for this learner was paused or removed. Private details are not shown.',
        ),
        findsOneWidget,
      );

      // Remove unavailable slot
      final removeFinder = find.byKey(
        const ValueKey('remove-member-member-revoked'),
      );
      await tester.ensureVisible(removeFinder);
      await tester.tap(removeFinder);
      await harness.settle(tester);
      await tester.tap(find.text('Remove from class').last);
      await harness.settle(tester);

      expect(find.text('Learner access unavailable'), findsNothing);
      expect(find.text('Fictional Learner A'), findsOneWidget);
    },
  );

  testWidgets(
    'revoked learner during group assignment closes dialog and refreshes unavailable state',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.serverChildren.add(childJson('child-a', 'Fictional Learner A'));
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
      );
      harness.http.on(
        'GET',
        '/practice-games',
        (_) => FakeResponse(200, [_manifestJson('copy_the_pattern', '1.0.0')]),
      );

      var revoked = false;
      harness.http.on(
        'GET',
        '/classes',
        (_) => FakeResponse(200, [
          {
            'id': 'class-1',
            'name': 'Room 4',
            'created_at': '2026-12-10T09:00:00Z',
            'eligible_count': revoked ? 0 : 1,
            'unavailable_count': revoked ? 1 : 0,
          },
        ]),
      );
      harness.http.on('GET', '/classes/class-1', (_) {
        return FakeResponse(200, {
          'id': 'class-1',
          'name': 'Room 4',
          'created_at': '2026-12-10T09:00:00Z',
          'members': [
            if (!revoked)
              {
                'id': 'member-a',
                'access_available': true,
                'unavailable_reason': null,
                'child_id': 'child-a',
                'child_name': 'Fictional Learner A',
                'age_band': '8_10',
                'avatar': null,
                'assignments': <Object>[],
              }
            else
              {
                'id': 'member-a',
                'access_available': false,
                'unavailable_reason': 'access_unavailable',
                'child_id': null,
                'child_name': null,
                'age_band': null,
                'avatar': null,
                'assignments': <Object>[],
              },
          ],
        });
      });
      harness.http.on('POST', '/classes/class-1/assignments', (_) {
        revoked = true;
        return const FakeResponse(403, {'detail': 'access revoked'});
      });

      await harness.pump(tester);
      await tester.tap(find.byKey(const Key('teacher-open-classes')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const ValueKey('teacher-class-class-1')));
      await harness.settle(tester);
      expect(find.text('Age 8 to 10'), findsOneWidget);

      await tester.tap(find.byKey(const Key('class-assign-group')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('group-assign-game')));
      await harness.settle(tester);
      await tester.tap(find.text('Copy the pattern').last);
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('group-assign-submit')));
      await harness.settle(tester);

      expect(
        find.text('Access has changed. Refresh to see what is available.'),
        findsOneWidget,
      );
      expect(find.text('Learner access unavailable'), findsOneWidget);
      expect(find.text('Fictional Learner A'), findsNothing);
    },
  );

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'teacher class detail renders cleanly at 2x text scale in ${lang.name}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final harness = AppHarness(signedIn: true);
        await harness.locale.set(lang);
        harness.http.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {...meJson, 'role': 'teacher'}),
        );
        harness.http.on(
          'GET',
          '/practice-games',
          (_) =>
              FakeResponse(200, [_manifestJson('copy_the_pattern', '1.0.0')]),
        );
        harness.http.on(
          'GET',
          '/classes',
          (_) => FakeResponse(200, [
            {
              'id': 'class-1',
              'name': 'Room 4',
              'created_at': '2026-12-10T09:00:00Z',
              'eligible_count': 1,
              'unavailable_count': 1,
            },
          ]),
        );
        harness.http.on('GET', '/classes/class-1', (_) {
          return FakeResponse(200, {
            'id': 'class-1',
            'name': 'Room 4',
            'created_at': '2026-12-10T09:00:00Z',
            'members': [
              {
                'id': 'member-a',
                'access_available': true,
                'unavailable_reason': null,
                'child_id': 'child-a',
                'child_name': 'Fictional Learner A',
                'age_band': '8_10',
                'avatar': null,
                'assignments': [
                  {
                    'id': 'asgn-1',
                    'activity': 'copy_the_pattern',
                    'due_date': '2026-12-15',
                    'created_at': '2026-12-10T09:10:00Z',
                    'completed': false,
                    'completed_at': null,
                  },
                ],
              },
              {
                'id': 'member-revoked',
                'access_available': false,
                'unavailable_reason': 'access_unavailable',
                'child_id': null,
                'child_name': null,
                'age_band': null,
                'avatar': null,
                'assignments': <Object>[],
              },
            ],
          });
        });

        await harness.pump(tester);
        await tester.tap(find.byKey(const Key('teacher-open-classes')));
        await harness.settle(tester);
        await tester.tap(find.byKey(const ValueKey('teacher-class-class-1')));
        await harness.settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Fictional Learner A'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('class-member-unavailable-member-revoked')),
          findsOneWidget,
        );
        final direction = Directionality.of(
          tester.element(find.text('Fictional Learner A')),
        );
        expect(
          direction,
          lang == AppLanguage.urdu ? TextDirection.rtl : TextDirection.ltr,
        );
      },
    );
  }
}
