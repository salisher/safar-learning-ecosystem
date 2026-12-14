import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  testWidgets(
    'admin searches access audit history, filters by revocation, and inspects details',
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
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'admin-1',
          'role': 'admin',
          'name': 'Demo Admin',
        }),
      );
      harness.http.on(
        'GET',
        '/users',
        (_) => const FakeResponse(200, {
          'items': <Object>[],
          'total': 0,
          'limit': 20,
          'offset': 0,
          'has_more': false,
        }),
      );

      final auditEvents = <Map<String, dynamic>>[
        {
          'id': 'grant-revoked:g1',
          'source': 'care_team_grant',
          'action_type': 'grant_revoked',
          'actor_user_id': 'guardian-1',
          'actor_name': 'Demo Guardian',
          'target_user_id': 'teacher-1',
          'target_name': 'Fictional Teacher',
          'child_id': 'child-abc12345',
          'outcome': 'recorded',
          'detail': 'Revoked teacher access',
          'occurred_at': '2026-12-11T10:15:00Z',
        },
        {
          'id': 'grant-created:g1',
          'source': 'care_team_grant',
          'action_type': 'grant_created',
          'actor_user_id': 'guardian-1',
          'actor_name': 'Demo Guardian',
          'target_user_id': 'teacher-1',
          'target_name': 'Fictional Teacher',
          'child_id': 'child-abc12345',
          'outcome': 'granted',
          'detail': 'Granted teacher access',
          'occurred_at': '2026-12-11T09:00:00Z',
        },
      ];

      harness.http.on('GET', '/admin/audit-events', (req) {
        final actionFilter = req.query['action_type'];
        final filtered = [
          for (final item in auditEvents)
            if (actionFilter == null || item['action_type'] == actionFilter)
              item,
        ];
        return FakeResponse(200, {
          'items': filtered,
          'total': filtered.length,
          'limit': 25,
          'offset': 0,
          'has_more': false,
        });
      });

      await harness.pump(tester);
      await tester.ensureVisible(find.byKey(const Key('admin-tab-audit')));
      await tester.tap(find.byKey(const Key('admin-tab-audit')));
      await harness.settle(tester);

      expect(
        find.byKey(const ValueKey('audit-event-grant-created:g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('audit-event-grant-revoked:g1')),
        findsOneWidget,
      );
      expect(find.textContaining('Fictional Teacher'), findsNWidgets(2));

      // Filter strictly to revocations
      await tester.tap(
        find.byKey(const ValueKey('audit-filter-grant_revoked')),
      );
      await harness.settle(tester);
      expect(
        find.byKey(const ValueKey('audit-event-grant-revoked:g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('audit-event-grant-created:g1')),
        findsNothing,
      );

      // Open details dialog
      await tester.ensureVisible(
        find.byKey(const ValueKey('audit-event-grant-revoked:g1')),
      );
      await tester.tap(
        find.byKey(const ValueKey('audit-event-grant-revoked:g1')),
      );
      await harness.settle(tester);
      expect(find.text('Audit event details'), findsOneWidget);
      expect(find.textContaining('Demo Guardian'), findsWidgets);
      expect(find.textContaining('child-abc12345'), findsOneWidget);
      expect(find.text('Revoked teacher access'), findsWidgets);
    },
  );

  testWidgets(
    'admin creates a content draft, approves with note, and publishes with confirmation',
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
        (_) => FakeResponse(200, {
          ...meJson,
          'id': 'admin-1',
          'role': 'admin',
          'name': 'Demo Admin',
        }),
      );
      harness.http.on(
        'GET',
        '/users',
        (_) => const FakeResponse(200, {
          'items': <Object>[],
          'total': 0,
          'limit': 20,
          'offset': 0,
          'has_more': false,
        }),
      );

      final versions = <Map<String, dynamic>>[
        {
          'id': null,
          'source': 'builtin',
          'activity': 'copy_the_pattern',
          'activity_version': '1.0.0',
          'content_version': '2026.12.1',
          'status': 'published',
          'review_status': 'provisional_pending_content_review',
          'locales': ['en', 'ur', 'ur-Latn'],
          'has_approved_locales': true,
          'has_assets': true,
          'ready_to_publish': true,
          'created_by': null,
          'created_by_name': null,
          'approved_by': null,
          'approved_by_name': null,
          'approved_at': null,
          'approval_note': null,
          'published_by': null,
          'published_by_name': null,
          'published_at': null,
          'created_at': null,
        },
      ];

      harness.http.on('GET', '/admin/content-versions', (req) {
        final statusFilter = req.query['status'];
        final filtered = [
          for (final item in versions)
            if (statusFilter == null || item['status'] == statusFilter) item,
        ];
        return FakeResponse(200, filtered);
      });
      harness.http.on('POST', '/admin/content-versions', (req) {
        final body = req.data as Map<String, dynamic>;
        final created = {
          'id': 'cv-2',
          'source': 'managed',
          'activity': body['activity'],
          'activity_version': '1.0.0',
          'content_version': body['content_version'],
          'status': 'draft',
          'review_status': 'provisional_pending_content_review',
          'locales': body['locales'],
          'has_approved_locales': true,
          'has_assets': true,
          'ready_to_publish': false,
          'created_by': 'admin-1',
          'created_by_name': 'Demo Admin',
          'approved_by': null,
          'approved_by_name': null,
          'approved_at': null,
          'approval_note': null,
          'published_by': null,
          'published_by_name': null,
          'published_at': null,
          'created_at': '2026-12-11T10:00:00Z',
        };
        versions.insert(0, created);
        return FakeResponse(201, created);
      });
      harness.http.on('POST', '/admin/content-versions/cv-2/approve', (req) {
        final note = (req.data as Map<String, dynamic>)['note'] as String;
        final row = versions.firstWhere((e) => e['id'] == 'cv-2');
        row['status'] = 'approved';
        row['review_status'] = 'approved';
        row['ready_to_publish'] = true;
        row['approved_by'] = 'admin-1';
        row['approved_by_name'] = 'Demo Admin';
        row['approved_at'] = '2026-12-11T10:10:00Z';
        row['approval_note'] = note;
        return FakeResponse(200, row);
      });
      harness.http.on('POST', '/admin/content-versions/cv-2/publish', (_) {
        final row = versions.firstWhere((e) => e['id'] == 'cv-2');
        row['status'] = 'published';
        row['published_by'] = 'admin-1';
        row['published_by_name'] = 'Demo Admin';
        row['published_at'] = '2026-12-11T10:20:00Z';
        return FakeResponse(200, row);
      });

      await harness.pump(tester);
      await tester.ensureVisible(find.byKey(const Key('admin-tab-content')));
      await tester.tap(find.byKey(const Key('admin-tab-content')));
      await harness.settle(tester);

      expect(
        find.byKey(
          const ValueKey('content-version-copy_the_pattern-2026.12.1'),
        ),
        findsOneWidget,
      );

      // Create new draft 2026.12.2
      await tester.ensureVisible(find.byKey(const Key('content-new-draft')));
      await tester.tap(find.byKey(const Key('content-new-draft')));
      await harness.settle(tester);
      await tester.enterText(
        find.byKey(const Key('draft-version')),
        '2026.12.2',
      );
      await tester.ensureVisible(find.byKey(const Key('draft-submit')));
      await tester.tap(find.byKey(const Key('draft-submit')));
      await harness.settle(tester);

      expect(
        find.byKey(
          const ValueKey('content-version-copy_the_pattern-2026.12.2'),
        ),
        findsOneWidget,
      );
      // Draft shows Approve, never Publish before approval
      final approveBtn = find.byKey(const ValueKey('content-approve-cv-2'));
      final publishBtn = find.byKey(const ValueKey('content-publish-cv-2'));
      expect(approveBtn, findsOneWidget);
      expect(publishBtn, findsNothing);

      // Approve blocks blank note, then succeeds with note
      await tester.ensureVisible(approveBtn);
      await tester.tap(approveBtn);
      await harness.settle(tester);
      await tester.ensureVisible(find.byKey(const Key('approve-submit')));
      await tester.tap(find.byKey(const Key('approve-submit')));
      await harness.settle(tester);
      expect(
        find.text('Write an approval note before saving.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('approve-note')),
        'Urdu and English cues checked by content lead',
      );
      await tester.ensureVisible(find.byKey(const Key('approve-submit')));
      await tester.tap(find.byKey(const Key('approve-submit')));
      await harness.settle(tester);

      expect(approveBtn, findsNothing);
      expect(publishBtn, findsOneWidget);
      expect(
        find.text('Urdu and English cues checked by content lead'),
        findsOneWidget,
      );

      // Publish requires explicit confirmation
      await tester.ensureVisible(publishBtn);
      await tester.tap(publishBtn);
      await harness.settle(tester);
      await tester.ensureVisible(
        find.byKey(const Key('content-publish-confirm')),
      );
      await tester.tap(find.byKey(const Key('content-publish-confirm')));
      await harness.settle(tester);

      // Once published, neither Approve nor Publish is shown
      expect(approveBtn, findsNothing);
      expect(publishBtn, findsNothing);
    },
  );

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'admin audit and content tabs render cleanly at 2x text scale in ${lang.name}',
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
          '/users',
          (_) => const FakeResponse(200, {
            'items': <Object>[],
            'total': 0,
            'limit': 20,
            'offset': 0,
            'has_more': false,
          }),
        );
        harness.http.on(
          'GET',
          '/admin/audit-events',
          (_) => const FakeResponse(200, {
            'items': [
              {
                'id': 'grant-created:g1',
                'source': 'care_team_grant',
                'action_type': 'grant_created',
                'actor_user_id': 'guardian-1',
                'actor_name': 'Demo Guardian',
                'target_user_id': 'teacher-1',
                'target_name': 'Demo Teacher',
                'child_id': 'child-1',
                'outcome': 'granted',
                'detail': 'Granted teacher access',
                'occurred_at': '2026-12-11T09:00:00Z',
              },
            ],
            'total': 1,
            'limit': 25,
            'offset': 0,
            'has_more': false,
          }),
        );
        harness.http.on(
          'GET',
          '/admin/content-versions',
          (_) => const FakeResponse(200, [
            {
              'id': 'cv-1',
              'source': 'managed',
              'activity': 'copy_the_pattern',
              'activity_version': '1.0.0',
              'content_version': '2026.12.2',
              'status': 'draft',
              'review_status': 'provisional_pending_content_review',
              'locales': ['en', 'ur', 'ur-Latn'],
              'has_approved_locales': true,
              'has_assets': true,
              'ready_to_publish': false,
              'created_by': 'admin-1',
              'created_by_name': 'Demo Admin',
              'approved_by': null,
              'approved_by_name': null,
              'approved_at': null,
              'approval_note': null,
              'published_by': null,
              'published_by_name': null,
              'published_at': null,
              'created_at': '2026-12-11T09:00:00Z',
            },
          ]),
        );

        await harness.pump(tester);
        final expectedDir = lang == AppLanguage.urdu
            ? TextDirection.rtl
            : TextDirection.ltr;

        // Check Access history tab
        final auditTab = find.byKey(const Key('admin-tab-audit'));
        await tester.ensureVisible(auditTab);
        await tester.tap(auditTab);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Demo Guardian'), findsOneWidget);
        expect(
          Directionality.of(
            tester.element(find.textContaining('Demo Guardian')),
          ),
          expectedDir,
        );

        await tester.ensureVisible(find.byType(BackButton));
        await tester.tap(find.byType(BackButton));
        await harness.settle(tester);
        // Check Content review tab
        final contentTab = find.byKey(const Key('admin-tab-content'));
        await tester.ensureVisible(contentTab);
        await tester.tap(contentTab);
        await harness.settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('2026.12.2'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.textContaining('2026.12.2'))),
          expectedDir,
        );
      },
    );
  }
}
