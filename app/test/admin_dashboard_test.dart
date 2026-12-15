import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/admin_models.dart';
import 'package:safar/auth/auth_controller.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/ui/admin_staff_screens.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

const _account = {
  'id': 'fictional-staff',
  'name': 'Fictional Teacher',
  'phone': '+923123000004',
  'role': 'teacher',
  'is_active': true,
  'created_at': '2026-12-13T00:00:00Z',
  'deactivated_at': null,
  'can_deactivate': true,
};

final _inactive = {
  ..._account,
  'is_active': false,
  'can_deactivate': false,
  'deactivated_at': '2026-12-13T04:00:00Z',
  'deactivated_by': userId,
  'deactivation_reason': 'Fictional reassignment',
};

AppHarness _admin() {
  final harness = AppHarness(signedIn: true);
  harness.http
    ..on(
      'GET',
      '/auth/me',
      (_) =>
          FakeResponse(200, {...meJson, 'role': 'admin', 'name': 'Demo Admin'}),
    )
    ..on(
      'GET',
      '/admin/staff/summary',
      (_) => const FakeResponse(200, {
        'total': 25,
        'active': 24,
        'teachers': 21,
        'therapists': 3,
        'deactivated': 1,
      }),
    )
    ..on(
      'GET',
      '/admin/staff',
      (request) => _directory(offset: request.query['offset'] as int),
    )
    ..on(
      'GET',
      '/admin/reviews/queues',
      (_) => const FakeResponse(200, {'queues': []}),
    )
    ..on(
      'GET',
      '/admin/staff/fictional-staff',
      (_) => const FakeResponse(200, _account),
    );
  return harness;
}

FakeResponse _directory({
  int offset = 0,
  int total = 25,
  List<Map<String, dynamic>> items = const [_account],
}) => FakeResponse(200, {
  'items': items,
  'offset': offset,
  'limit': 20,
  'total': total,
});

Future<void> _tap(WidgetTester tester, AppHarness harness, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await harness.settle(tester);
}

void main() {
  test('admin query, create and deactivation payloads match the contract', () {
    final query = StaffDirectoryQuery(
      search: ' Teacher ',
      role: StaffRole.teacher,
      status: StaffStatus.active,
      page: 3,
    ).toJson();
    expect(query, {
      'search': 'Teacher',
      'role': 'teacher',
      'status': 'active',
      'offset': 40,
      'limit': 20,
    });
    expect(
      const CreateStaffRequest(
        name: ' Test ',
        phone: '+923123000004',
        role: StaffRole.admin,
      ).toJson(),
      {'name': 'Test', 'phone': '+923123000004', 'role': 'admin'},
    );
    expect(const DeactivateStaffRequest(' Reason ').toJson(), {
      'reason': 'Reason',
    });
    expect(
      StaffAccount.fromJson(_inactive).deactivationReason,
      'Fictional reassignment',
    );
  });

  testWidgets('directory loads, retries, paginates, searches and filters', (
    tester,
  ) async {
    final h = _admin();
    final queries = <Map<String, dynamic>>[];
    h.http.on('GET', '/admin/staff', (request) {
      queries.add(request.query);
      return queries.length == 1
          ? const FakeResponse.offline()
          : (request.query['search'] == 'missing'
                ? _directory(total: 0, items: [])
                : _directory(offset: request.query['offset'] as int));
    });
    await h.pump(tester);
    expect(find.text('Welcome, Demo Admin'), findsOneWidget);
    expect(find.text('25'), findsOneWidget);
    h.http.latency = const Duration(seconds: 1);
    await tester.tap(find.byKey(const Key('admin-directory')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    h.http.latency = Duration.zero;
    await tester.pump(const Duration(seconds: 1));
    await h.settle(tester);
    await tester.tap(find.text('Try again'));
    await h.settle(tester);
    expect(find.text('Fictional Teacher'), findsOneWidget);
    await _tap(tester, h, 'staff-next');
    expect(queries.last['offset'], 20);
    await _tap(tester, h, 'staff-previous');
    expect(queries.last['offset'], 0);
    await tester.enterText(find.byKey(const Key('staff-search')), 'missing');
    await tester.pump(const Duration(milliseconds: 310));
    await h.settle(tester);
    expect(queries.last['search'], 'missing');
    expect(find.text('No staff match your search or filters.'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await h.settle(tester);
    await _tap(tester, h, 'staff-role-filter');
    await tester.tap(find.text('Teacher').last);
    await h.settle(tester);
    expect(queries.last['role'], 'teacher');
    await _tap(tester, h, 'staff-status-filter');
    await tester.tap(find.text('Active').last);
    await h.settle(tester);
    expect(queries.last['status'], 'active');
  });

  testWidgets(
    'create validates, reports duplicates and reloads the directory',
    (tester) async {
      final h = _admin();
      final submissions = <Object?>[];
      h.http.on('POST', '/users', (request) {
        submissions.add(request.data);
        return submissions.length == 1
            ? const FakeResponse(409)
            : FakeResponse(201, {...meJson, ..._account});
      });
      await h.pump(tester);
      await _tap(tester, h, 'admin-directory');
      await _tap(tester, h, 'directory-create');
      await _tap(tester, h, 'create-staff-submit');
      expect(find.text('Enter the staff member’s full name.'), findsOneWidget);
      expect(submissions, isEmpty);
      await tester.enterText(
        find.byKey(const Key('create-staff-name')),
        'New Teacher',
      );
      await tester.enterText(
        find.byKey(const Key('create-staff-phone')),
        '0312 3000004',
      );
      await _tap(tester, h, 'create-staff-role');
      await tester.tap(find.text('Teacher').last);
      await h.settle(tester);
      await _tap(tester, h, 'create-staff-submit');
      expect(
        find.text('An account already uses this mobile number.'),
        findsOneWidget,
      );
      await _tap(tester, h, 'create-staff-submit');
      expect(submissions.last, {
        'name': 'New Teacher',
        'role': 'teacher',
        'phone': '+923123000004',
      });
      expect(find.text('Staff account created.'), findsOneWidget);
      expect(
        h.http.requests.where((r) => r.path == '/admin/staff'),
        hasLength(2),
      );
    },
  );

  testWidgets(
    'details show confirmation, require a reason and update after deactivation',
    (tester) async {
      final h = _admin();
      var deactivated = false;
      h.http
        ..on(
          'GET',
          '/admin/staff',
          (_) =>
              _directory(total: 1, items: [deactivated ? _inactive : _account]),
        )
        ..on('POST', '/admin/staff/fictional-staff/deactivate', (request) {
          expect(request.data, {'reason': 'Fictional reassignment'});
          deactivated = true;
          return FakeResponse(200, _inactive);
        });
      await h.pump(tester);
      await _tap(tester, h, 'admin-directory');
      await _tap(tester, h, 'staff-details-fictional-staff');
      expect(find.text('Created on'), findsOneWidget);
      await _tap(tester, h, 'details-deactivate');
      expect(find.text('Deactivate account?'), findsOneWidget);
      await _tap(tester, h, 'staff-deactivation-submit');
      expect(
        find.text('Write a reason to deactivate this account.'),
        findsOneWidget,
      );
      expect(deactivated, isFalse);
      await tester.enterText(
        find.byKey(const Key('staff-deactivation-reason')),
        ' Fictional reassignment ',
      );
      await _tap(tester, h, 'staff-deactivation-submit');
      expect(find.text('Fictional reassignment'), findsOneWidget);
      expect(find.byKey(const Key('details-deactivate')), findsNothing);
      await tester.pageBack();
      await h.settle(tester);
      expect(find.text('Deactivated'), findsOneWidget);
      expect(
        find.byKey(const Key('staff-deactivate-fictional-staff')),
        findsNothing,
      );
    },
  );

  testWidgets('review provides retry and a privacy-preserving empty state', (
    tester,
  ) async {
    final h = _admin();
    var available = false;
    h.http.on(
      'GET',
      '/admin/reviews/queues',
      (_) => available
          ? const FakeResponse(200, {'queues': []})
          : const FakeResponse(503),
    );
    await h.pump(tester);
    await _tap(tester, h, 'admin-reviews');
    available = true;
    await tester.tap(find.text('Try again'));
    await h.settle(tester);
    expect(find.text('No review queues available'), findsOneWidget);
    expect(
      h.http.requests.where(
        (request) =>
            request.path == '/safety-flags' ||
            request.path == '/support-signals',
      ),
      isEmpty,
    );
  });

  testWidgets('a refused session clears the admin route stack', (tester) async {
    final h = _admin();
    h.http
      ..on('GET', '/admin/staff', (_) => const FakeResponse(401))
      ..on('POST', '/auth/refresh', (_) => const FakeResponse(401));
    await h.pump(tester);
    await _tap(tester, h, 'admin-directory');
    expect(h.auth.status, AuthStatus.signedOut);
    expect(await h.tokens.read(), isNull);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(find.byKey(const Key('staff-search')), findsNothing);
    expect(
      h.http.requests.where((request) => request.path == '/auth/refresh'),
      hasLength(1),
    );
  });

  for (final role in ['guardian', 'teacher', 'therapist']) {
    testWidgets('$role has no admin links and a pushed staff form is blocked', (
      tester,
    ) async {
      final h = _admin();
      h.http.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse(200, {...meJson, 'role': role}),
      );
      await h.pump(tester);
      expect(find.byKey(const Key('admin-directory')), findsNothing);
      final context = tester.element(find.byType(Scaffold).first);
      Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const CreateStaffScreen()),
      );
      await h.settle(tester);
      expect(
        find.text('You need an active admin account to open this page.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('create-staff-submit')), findsNothing);
      expect(
        h.http.requests.where((request) => request.path.startsWith('/admin')),
        isEmpty,
      );
    });
  }

  for (final language in AppLanguage.values) {
    for (final size in const [
      Size(390, 844),
      Size(768, 1024),
      Size(1024, 800),
      Size(1366, 768),
      Size(1920, 1080),
    ]) {
      testWidgets('${language.name} at $size with doubled text and Calm Mode', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final h = _admin();
        await h.locale.set(language);
        await h.comfort.setCalmMode(true);
        await h.pump(tester);
        final controls = tester.element(
          find.byKey(const Key('admin-directory')),
        );
        expect(
          Directionality.of(controls),
          language == AppLanguage.urdu ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(MediaQuery.textScalerOf(controls).scale(16), 32);
        final l10n = AppLocalizations.of(controls);
        expect(find.text(l10n.adminWelcome('Demo Admin')), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus?.context, isNotNull);
        await _tap(tester, h, 'admin-create');
        expect(find.text(l10n.adminName), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(BackButton));
        await h.settle(tester);
        await _tap(tester, h, 'admin-reviews');
        expect(find.text(l10n.adminNoQueues), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(BackButton));
        await h.settle(tester);
        await _tap(tester, h, 'admin-directory');
        expect(find.text(l10n.adminSearch), findsOneWidget);
        await _tap(tester, h, 'staff-details-fictional-staff');
        await _tap(tester, h, 'details-deactivate');
        expect(find.text(l10n.adminDeactivateTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
