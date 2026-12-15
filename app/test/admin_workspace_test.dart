import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

Future<void> tapKey(WidgetTester tester, AppHarness harness, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await harness.settle(tester);
}

void main() {
  testWidgets(
    'admin restores the last screen and saved staff status after restart',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http
        ..on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {...meJson, 'role': 'admin'}),
        )
        ..on(
          'GET',
          '/admin/staff',
          (_) => const FakeResponse(200, {
            'items': <Object>[],
            'total': 0,
            'offset': 0,
            'limit': 20,
          }),
        )
        ..on(
          'GET',
          '/admin/reviews/queues',
          (_) => const FakeResponse(200, {'queues': <Object>[]}),
        );
      await harness.pump(tester);
      await tapKey(tester, harness, 'admin-directory');
      final status = find.descendant(
        of: find.byKey(const Key('staff-status-filter')),
        matching: find.byType(DropdownButton<String>),
      );
      await tester.tap(status);
      await harness.settle(tester);
      await tester.tap(find.text('Deactivated').last);
      await harness.settle(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await harness.settle(tester);
      await tapKey(tester, harness, 'admin-reviews');

      await tester.pumpWidget(const SizedBox.shrink());
      await harness.pump(tester);
      await harness.settle(tester);
      expect(
        harness.http.requests.where(
          (item) => item.path == '/admin/reviews/queues',
        ),
        hasLength(2),
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await harness.settle(tester);
      harness.http.requests.clear();
      await tapKey(tester, harness, 'admin-directory');
      final request = harness.http.requests.lastWhere(
        (item) => item.path == '/admin/staff',
      );
      expect(request.query['status'], 'deactivated');
    },
  );

  testWidgets(
    'admin creates and deactivates a staff account with reason and inspects audit trail',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/admin/staff/summary',
        (_) => const FakeResponse(200, {
          'total': 1,
          'active': 1,
          'teachers': 0,
          'therapists': 0,
          'deactivated': 0,
        }),
      );
      const adminId = 'admin-1';
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {
          ...meJson,
          'id': adminId,
          'role': 'admin',
          'name': 'Demo Admin',
        }),
      );

      final staff = <Map<String, dynamic>>[
        {
          'id': adminId,
          'can_deactivate': false,
          'role': 'admin',
          'phone': '+923000000001',
          'name': 'Demo Admin',
          'is_active': true,
          'created_at': '2026-12-01T09:00:00Z',
          'deactivated_at': null,
          'deactivated_by': null,
          'deactivated_by_name': null,
          'deactivation_reason': null,
        },
      ];
      final auditByUser = <String, List<Map<String, dynamic>>>{};

      harness.http.on('GET', '/admin/staff', (req) {
        final activeFilter = req.query['is_active'];
        final filtered = [
          for (final item in staff)
            if (activeFilter == null || item['is_active'] == activeFilter) item,
        ];
        return FakeResponse(200, {
          'items': filtered,
          'total': filtered.length,
          'limit': 20,
          'offset': 0,
          'has_more': false,
        });
      });
      harness.http.on('POST', '/users', (req) {
        final body = req.data as Map<String, dynamic>;
        final created = {
          'id': 'staff-new',
          'can_deactivate': true,
          'role': body['role'],
          'phone': body['phone'],
          'name': body['name'],
          'is_active': true,
          'created_at': '2026-12-11T09:00:00Z',
          'deactivated_at': null,
          'deactivated_by': null,
          'deactivated_by_name': null,
          'deactivation_reason': null,
        };
        staff.add(created);
        auditByUser['staff-new'] = [
          {
            'id': 'audit-1',
            'target_user_id': 'staff-new',
            'actor_user_id': adminId,
            'actor_name': 'Demo Admin',
            'action': 'created',
            'reason': null,
            'created_at': '2026-12-11T09:00:00Z',
          },
        ];
        return FakeResponse(201, {
          'id': 'staff-new',
          'can_deactivate': true,
          'role': body['role'],
          'phone': body['phone'],
          'name': body['name'],
          'guardian_id': null,
          'is_active': true,
        });
      });
      harness.http.on('POST', '/admin/staff/staff-new/deactivate', (req) {
        final reason = (req.data as Map<String, dynamic>)['reason'] as String;
        final row = staff.firstWhere((e) => e['id'] == 'staff-new');
        row['is_active'] = false;
        row['can_deactivate'] = false;
        row['deactivated_at'] = '2026-12-11T10:00:00Z';
        row['deactivated_by'] = adminId;
        row['deactivated_by_name'] = 'Demo Admin';
        row['deactivation_reason'] = reason;
        auditByUser['staff-new']!.insert(0, {
          'id': 'audit-2',
          'target_user_id': 'staff-new',
          'actor_user_id': adminId,
          'actor_name': 'Demo Admin',
          'action': 'deactivated',
          'reason': reason,
          'created_at': '2026-12-11T10:00:00Z',
        });
        return FakeResponse(200, row);
      });
      harness.http.on(
        'GET',
        '/users/staff-new/audit',
        (_) => FakeResponse(200, auditByUser['staff-new'] ?? const []),
      );

      await harness.pump(tester);

      await tapKey(tester, harness, 'admin-directory');
      // Admin's own row does not offer self-deactivation
      expect(find.text('Demo Admin'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('staff-deactivate-admin-1')),
        findsNothing,
      );

      // Add a fictional teacher
      await tapKey(tester, harness, 'directory-create');
      await harness.settle(tester);
      await tester.enterText(
        find.byKey(const Key('create-staff-name')),
        'Fictional Teacher Two',
      );
      await tester.enterText(
        find.byKey(const Key('create-staff-phone')),
        '+923000000099',
      );
      await tapKey(tester, harness, 'create-staff-role');
      await tester.tap(find.text('Teacher').last);
      await harness.settle(tester);
      await tapKey(tester, harness, 'create-staff-submit');
      await harness.settle(tester);
      expect(find.text('Fictional Teacher Two'), findsOneWidget);

      // Deactivate requires a non-blank reason
      final deactivateBtn = find.byKey(
        const ValueKey('staff-deactivate-staff-new'),
      );
      await tester.ensureVisible(deactivateBtn);
      await tester.tap(deactivateBtn);
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('staff-deactivation-submit')));
      await harness.settle(tester);
      expect(
        find.text('Write a reason to deactivate this account.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('staff-deactivation-reason')),
        'Completed term contract',
      );
      await tester.tap(find.byKey(const Key('staff-deactivation-submit')));
      await harness.settle(tester);

      harness.http.on(
        'GET',
        '/admin/staff/staff-new',
        (_) => FakeResponse(200, staff.last),
      );
      await tapKey(tester, harness, 'staff-details-staff-new');
      expect(deactivateBtn, findsNothing);
      expect(find.textContaining('Completed term contract'), findsOneWidget);

      // Audit trail shows both deactivated and created events
      final auditBtn = find.byKey(const ValueKey('staff-audit-staff-new'));
      await tester.ensureVisible(auditBtn);
      await tester.tap(auditBtn);
      await harness.settle(tester);
      expect(find.text('Account deactivated'), findsOneWidget);
      expect(find.text('Account created'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Completed term contract'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'admin reviews safety flags and support signals with confirmation',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/admin/staff/summary',
        (_) => const FakeResponse(200, {
          'total': 1,
          'active': 1,
          'teachers': 0,
          'therapists': 0,
          'deactivated': 0,
        }),
      );
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'id': 'admin-1', 'role': 'admin'}),
      );
      harness.http.on(
        'GET',
        '/admin/staff',
        (_) => const FakeResponse(200, {
          'items': <Object>[],
          'total': 0,
          'limit': 20,
          'offset': 0,
          'has_more': false,
        }),
      );

      var flagStatus = 'open';
      var signalStatus = 'pending_review';
      harness.http.on('GET', '/safety-flags', (req) {
        if (req.query['status'] != flagStatus) {
          return const FakeResponse(200, <Object>[]);
        }
        return FakeResponse(200, [
          {
            'id': 'flag-1',
            'child_id': 'child-1234',
            'rule': 'sustained_low_score',
            'status': flagStatus,
            'evidence': {
              'reviews': [
                if (flagStatus != 'open')
                  {
                    'status': flagStatus,
                    'note': 'Followed up with coordinator',
                    'by': 'admin-1',
                    'at': '2026-12-11T09:30:00Z',
                  },
              ],
            },
            'reviewer_id': flagStatus == 'open' ? null : 'admin-1',
            'created_at': '2026-12-10T09:00:00Z',
            'updated_at': '2026-12-10T09:00:00Z',
          },
        ]);
      });
      harness.http.on('PATCH', '/safety-flags/flag-1', (req) {
        flagStatus = (req.data as Map<String, dynamic>)['status'] as String;
        return FakeResponse(200, {
          'id': 'flag-1',
          'child_id': 'child-1234',
          'rule': 'sustained_low_score',
          'status': flagStatus,
          'evidence': {
            'reviews': [
              {
                'status': flagStatus,
                'note': (req.data as Map<String, dynamic>)['note'],
                'by': 'admin-1',
                'at': '2026-12-11T09:30:00Z',
              },
            ],
          },
          'reviewer_id': 'admin-1',
          'created_at': '2026-12-10T09:00:00Z',
          'updated_at': '2026-12-11T09:30:00Z',
        });
      });

      harness.http.on('GET', '/support-signals', (req) {
        if (req.query['status'] != signalStatus) {
          return const FakeResponse(200, <Object>[]);
        }
        return FakeResponse(200, [
          {
            'id': 'sig-1',
            'child_id': 'child-1234',
            'kind': 'speech_concern',
            'origin': 'guardian',
            'status': signalStatus,
            'submitted_by': 'guardian-1',
            'note': 'Parent asked for a check',
            'evidence': <String, dynamic>{},
            'reviewer_id': signalStatus == 'pending_review' ? null : 'admin-1',
            'reviewed_at': null,
            'created_at': '2026-12-10T09:00:00Z',
          },
        ]);
      });
      harness.http.on('PATCH', '/support-signals/sig-1', (req) {
        signalStatus = (req.data as Map<String, dynamic>)['status'] as String;
        return FakeResponse(200, {
          'id': 'sig-1',
          'child_id': 'child-1234',
          'kind': 'speech_concern',
          'origin': 'guardian',
          'status': signalStatus,
          'submitted_by': 'guardian-1',
          'note': 'Parent asked for a check',
          'evidence': <String, dynamic>{},
          'reviewer_id': 'admin-1',
          'reviewed_at': '2026-12-11T09:35:00Z',
          'created_at': '2026-12-10T09:00:00Z',
        });
      });

      await harness.pump(tester);
      harness.http.on(
        'GET',
        '/admin/reviews/queues',
        (_) => const FakeResponse(200, {
          'queues': [
            {'key': 'safety_flags'},
            {'key': 'support_signals'},
          ],
        }),
      );
      await tapKey(tester, harness, 'admin-reviews');
      await harness.settle(tester);

      expect(find.byKey(const ValueKey('safety-flag-flag-1')), findsOneWidget);
      final flagReviewBtn = find.byKey(const ValueKey('flag-review-flag-1'));
      await tester.ensureVisible(flagReviewBtn);
      await tester.tap(flagReviewBtn);
      await harness.settle(tester);
      await tester.enterText(
        find.byKey(const Key('review-flag-note')),
        'Followed up with coordinator',
      );
      await tester.tap(find.byKey(const Key('review-flag-submit')));
      await harness.settle(tester);
      expect(find.byKey(const ValueKey('safety-flag-flag-1')), findsNothing);

      // Switch to Support signals and confirm pending signal
      final supportQueueBtn = find.byKey(const Key('admin-queue-support'));
      await tester.ensureVisible(supportQueueBtn);
      await tester.tap(supportQueueBtn);
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('support-signal-sig-1')),
        findsOneWidget,
      );
      final confirmSignalBtn = find.byKey(
        const ValueKey('signal-confirm-sig-1'),
      );
      await tester.ensureVisible(confirmSignalBtn);
      await tester.tap(confirmSignalBtn);
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('confirm-signal-review')));
      await harness.settle(tester);
      expect(find.byKey(const ValueKey('support-signal-sig-1')), findsNothing);
    },
  );

  testWidgets('non-admin roles never see admin controls', (tester) async {
    for (final role in ['teacher', 'therapist']) {
      final harness = AppHarness(signedIn: true);
      harness.http.on(
        'GET',
        '/admin/staff/summary',
        (_) => const FakeResponse(200, {
          'total': 1,
          'active': 1,
          'teachers': 0,
          'therapists': 0,
          'deactivated': 0,
        }),
      );
      harness.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': role}),
      );
      await harness.pump(tester);
      expect(find.byKey(const Key('admin-directory')), findsNothing);
      expect(find.byKey(const Key('admin-reviews')), findsNothing);
    }
  });

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'admin workspace renders cleanly at 2x text scale in ${lang.name}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final harness = AppHarness(signedIn: true);
        harness.http.on(
          'GET',
          '/admin/staff/summary',
          (_) => const FakeResponse(200, {
            'total': 1,
            'active': 1,
            'teachers': 0,
            'therapists': 0,
            'deactivated': 0,
          }),
        );
        await harness.locale.set(lang);
        harness.http.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse(200, {
            ...meJson,
            'id': 'admin-1',
            'role': 'admin',
            'name': 'Demo Admin',
          }),
        );
        harness.http.on(
          'GET',
          '/admin/staff',
          (_) => const FakeResponse(200, {
            'items': [
              {
                'id': 'staff-2',
                'can_deactivate': true,
                'role': 'teacher',
                'phone': '+923000000003',
                'name': 'Demo Teacher',
                'is_active': true,
                'created_at': '2026-12-01T09:00:00Z',
                'deactivated_at': null,
                'deactivated_by': null,
                'deactivated_by_name': null,
                'deactivation_reason': null,
              },
            ],
            'total': 1,
            'limit': 20,
            'offset': 0,
            'has_more': false,
          }),
        );

        await harness.pump(tester);
        await tapKey(tester, harness, 'admin-directory');
        expect(tester.takeException(), isNull);
        expect(find.text('Demo Teacher'), findsOneWidget);
        final direction = Directionality.of(
          tester.element(find.text('Demo Teacher')),
        );
        expect(
          direction,
          lang == AppLanguage.urdu ? TextDirection.rtl : TextDirection.ltr,
        );
      },
    );
  }
}
