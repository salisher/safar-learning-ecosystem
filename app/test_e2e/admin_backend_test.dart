import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/admin_models.dart';
import 'package:safar/api/api_client.dart';
import 'package:safar/auth/auth_controller.dart';
import 'package:safar/auth/token_store.dart';

const _baseUrl = String.fromEnvironment('E2E_API_BASE_URL');

Future<void> _signIn(AuthController auth, String phone) async {
  final result = await auth.requestCode(phone);
  expect(result.devCode, isNotNull, reason: 'Use a seeded development API.');
  await auth.verifyCode(phone, result.devCode!);
}

void main() {
  test('live staff lifecycle revokes a separate Flutter session', () async {
    AuthController client() {
      final store = MemoryTokenStore();
      late final AuthController auth;
      final api = ApiClient(
        baseUrl: _baseUrl,
        tokenStore: store,
        onSessionEnded: () => auth.handleSessionEnded(),
      );
      addTearDown(() => api.dio.close(force: true));
      return auth = AuthController(api: api, tokenStore: store);
    }

    final admin = client();
    final teacher = client();
    await _signIn(admin, '+923000000001');
    expect(admin.user?.role, 'admin');
    final suffix = Random.secure().nextInt(10000000).toString().padLeft(7, '0');
    final phone = '+92318$suffix';
    final name = 'Fictional E2E Teacher $suffix';
    final request = CreateStaffRequest(
      name: name,
      phone: phone,
      role: StaffRole.teacher,
    );
    final created = await admin.api.createStaff(request);
    expect(created.name, name);
    await expectLater(
      admin.api.createStaff(request),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
    );

    final directory = await admin.api.staffDirectory(
      StaffDirectoryQuery(
        search: phone,
        role: StaffRole.teacher,
        status: StaffStatus.active,
        pageSize: 1,
      ),
    );
    expect(directory.items.single.id, created.id);
    expect((await admin.api.staffDetails(created.id)).canDeactivate, isTrue);
    expect((await admin.api.adminReviewWorkspace()).queues, isEmpty);

    await _signIn(teacher, phone);
    expect(teacher.user?.role, 'teacher');
    expect(await teacher.api.teacherClasses(), isEmpty);
    await expectLater(
      teacher.api.staffSummary(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    final old = (await teacher.tokenStore.read())!;
    final updated = await admin.api.deactivateStaff(
      created.id,
      const DeactivateStaffRequest('Fictional integration test'),
    );
    expect(updated.isActive, isFalse);
    expect(updated.deactivatedBy, admin.user?.id);
    expect(updated.deactivationReason, 'Fictional integration test');

    await expectLater(
      teacher.api.teacherClasses(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );
    expect(teacher.status, AuthStatus.signedOut);
    expect(await teacher.tokenStore.read(), isNull);
    final replay = teacher.api.dio.post<void>(
      '/auth/refresh',
      data: {'refresh_token': old.refreshToken},
    );
    await expectLater(
      replay,
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
  }, skip: _baseUrl.isEmpty);
}
