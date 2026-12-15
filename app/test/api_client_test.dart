import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/api_client.dart';
import 'package:safar/auth/token_store.dart';

import 'support/fake_http.dart';

const _me = {
  'id': '7d0f7c38-7c4b-4bd4-9c7e-8f2b0f0a1a11',
  'role': 'guardian',
  'phone': '+923001234567',
  'name': null,
  'guardian_id': null,
  'is_active': true,
};

Map<String, dynamic> _tokenOut(String access, String refresh) => {
  'access_token': access,
  'token_type': 'bearer',
  'refresh_token': refresh,
  'expires_in': 3600,
  'user_id': '7d0f7c38-7c4b-4bd4-9c7e-8f2b0f0a1a11',
  'role': 'guardian',
};

void main() {
  late FakeHttpAdapter http;
  late MemoryTokenStore tokens;
  late int sessionEnded;
  late DateTime now;
  late ApiClient api;

  /// A server that rotates refresh tokens like the real one: each refresh token
  /// works once; `/auth/me` accepts only the newest access token.
  late int refreshCalls;
  late String validAccess;
  late String validRefresh;

  void rotatingServer() {
    refreshCalls = 0;
    validAccess = 'access-0';
    validRefresh = 'refresh-0';
    http
      ..on('POST', '/auth/refresh', (r) {
        refreshCalls++;
        if ((r.data as Map)['refresh_token'] != validRefresh) {
          return const FakeResponse(401, {'detail': 'sign in again'});
        }
        validAccess = 'access-$refreshCalls';
        validRefresh = 'refresh-$refreshCalls';
        return FakeResponse(200, _tokenOut(validAccess, validRefresh));
      })
      ..on(
        'GET',
        '/auth/me',
        (r) => r.headers['Authorization'] == 'Bearer $validAccess'
            ? const FakeResponse(200, _me)
            : const FakeResponse(401, {'detail': 'invalid or expired token'}),
      );
  }

  setUp(() {
    http = FakeHttpAdapter();
    tokens = MemoryTokenStore();
    sessionEnded = 0;
    now = DateTime.utc(2026, 11, 5, 12);
    api = ApiClient(
      baseUrl: 'http://backend.test',
      tokenStore: tokens,
      onSessionEnded: () => sessionEnded++,
      dio: Dio()..httpClientAdapter = http,
      now: () => now,
    );
  });

  Future<void> signedInWith(String access, String refresh, {Duration? left}) =>
      tokens.write(
        StoredTokens(
          accessToken: access,
          refreshToken: refresh,
          accessExpiresAt: now.add(left ?? const Duration(days: 7)),
        ),
      );

  test(
    'expired access token refreshes before reading Week 1 progress',
    () async {
      rotatingServer();
      await signedInWith(
        'access-0',
        'refresh-0',
        left: const Duration(hours: 1),
      );
      now = now.add(const Duration(hours: 2));
      http.on('GET', '/children/child/week1-progress', (request) {
        expect(request.headers['Authorization'], 'Bearer access-1');
        return const FakeResponse(200, {
          'completed_day_indices': [1, 3],
          'total_days': 7,
        });
      });
      expect((await api.week1Progress('child')).completedDayIndices, {1, 3});
      expect(refreshCalls, 1);
      expect((await tokens.read())!.refreshToken, 'refresh-1');
      expect(sessionEnded, 0);
    },
  );

  test(
    'requestOtp sends the phone without a token and reads dev_code',
    () async {
      await signedInWith('old', 'old-refresh');
      http.on(
        'POST',
        '/auth/otp/request',
        (_) => const FakeResponse(200, {'sent': true, 'dev_code': '123456'}),
      );

      final result = await api.requestOtp('+923001234567');

      expect(result.devCode, '123456');
      expect(http.requests.single.data, {'phone': '+923001234567'});
      expect(
        http.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
    },
  );

  test('verifyOtp saves the access token, refresh token and expiry', () async {
    http.on(
      'POST',
      '/auth/otp/verify',
      (_) => FakeResponse(200, _tokenOut('jwt', 'r1')),
    );

    final token = await api.verifyOtp('+923001234567', '123456');

    expect(token.role, 'guardian');
    final stored = (await tokens.read())!;
    expect(stored.accessToken, 'jwt');
    expect(stored.refreshToken, 'r1');
    expect(stored.accessExpiresAt, now.add(const Duration(hours: 1)));
  });

  test('a refused code saves nothing and ends no session', () async {
    http.on(
      'POST',
      '/auth/otp/verify',
      (_) => const FakeResponse(401, {'detail': 'wrong code'}),
    );

    await expectLater(
      api.verifyOtp('+923001234567', '000000'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiErrorKind.unauthorized,
        ),
      ),
    );
    expect(await tokens.read(), isNull);
    expect(sessionEnded, 0);
  });

  test('authenticated calls carry the bearer token', () async {
    rotatingServer();
    await signedInWith('access-0', 'refresh-0');

    expect((await api.me()).role, 'guardian');
    expect(http.requests.single.headers['Authorization'], 'Bearer access-0');
  });

  test('refreshes before the access token expires', () async {
    rotatingServer();
    await signedInWith(
      'access-0',
      'refresh-0',
      left: const Duration(minutes: 5),
    );

    await api.me();

    expect(http.requests.map((r) => r.path), ['/auth/refresh', '/auth/me']);
    expect(http.requests.last.headers['Authorization'], 'Bearer access-1');
    final stored = (await tokens.read())!;
    expect(stored.refreshToken, 'refresh-1', reason: 'the rotated token');
    expect(stored.accessExpiresAt, now.add(const Duration(hours: 1)));
  });

  test('a 401 refreshes once and retries with the new token', () async {
    rotatingServer();
    validAccess = 'revoked-elsewhere';
    await signedInWith('access-0', 'refresh-0');

    expect((await api.me()).role, 'guardian');

    expect(http.requests.map((r) => r.path), [
      '/auth/me',
      '/auth/refresh',
      '/auth/me',
    ]);
    expect(sessionEnded, 0);
  });

  test(
    'concurrent 401s share one refresh: the spent token is never replayed',
    () async {
      rotatingServer();
      validAccess = 'revoked-elsewhere';
      http.latency = const Duration(milliseconds: 20);
      await signedInWith('access-0', 'refresh-0');

      final users = await Future.wait([api.me(), api.me(), api.me()]);

      expect(users, hasLength(3));
      expect(refreshCalls, 1);
      expect(sessionEnded, 0);
      expect((await tokens.read())!.refreshToken, 'refresh-1');

      // A later 401 from an old in-flight request doesn't refresh again either.
      final again = await api.refresh(staleAccessToken: 'access-0');
      expect(again, RefreshResult.refreshed);
      expect(refreshCalls, 1);
    },
  );

  test('a refused refresh ends the session', () async {
    rotatingServer();
    validAccess = 'revoked-elsewhere';
    validRefresh = 'revoked-too';
    await signedInWith('access-0', 'refresh-0');

    await expectLater(
      api.me(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiErrorKind.unauthorized,
        ),
      ),
    );
    expect(await tokens.read(), isNull);
    expect(sessionEnded, 1);
  });

  test('an unreachable refresh keeps the session', () async {
    rotatingServer();
    validAccess = 'revoked-elsewhere';
    http.on('POST', '/auth/refresh', (_) => const FakeResponse.offline());
    await signedInWith('access-0', 'refresh-0');

    await expectLater(api.me(), throwsA(isA<ApiException>()));

    expect((await tokens.read())!.refreshToken, 'refresh-0');
    expect(sessionEnded, 0);
  });

  test(
    'an expiring token with the server unreachable still tries the call',
    () async {
      rotatingServer();
      http.on('POST', '/auth/refresh', (_) => const FakeResponse(503));
      await signedInWith(
        'access-0',
        'refresh-0',
        left: const Duration(minutes: 1),
      );

      expect((await api.me()).role, 'guardian');
      expect(sessionEnded, 0);
    },
  );

  test('logout revokes the refresh token and clears the tokens', () async {
    http.on('POST', '/auth/logout', (_) => const FakeResponse(204));
    await signedInWith('access-0', 'refresh-0');

    await api.logout();

    expect(http.requests.single.path, '/auth/logout');
    expect(http.requests.single.data, {'refresh_token': 'refresh-0'});
    expect(await tokens.read(), isNull);
  });

  test('logout offline still signs out on the device', () async {
    http.on('POST', '/auth/logout', (_) => const FakeResponse.offline());
    await signedInWith('access-0', 'refresh-0');

    await api.logout();

    expect(await tokens.read(), isNull);
  });

  test(
    'logout waits for a refresh in flight and revokes the new token',
    () async {
      rotatingServer();
      http
        ..latency = const Duration(milliseconds: 20)
        ..on('POST', '/auth/logout', (_) => const FakeResponse(204));
      await signedInWith('access-0', 'refresh-0');

      final refreshing = api.refresh(staleAccessToken: 'access-0');
      await Future<void>.delayed(Duration.zero);
      await api.logout();
      await refreshing;

      expect(http.requests.last.path, '/auth/logout');
      expect(http.requests.last.data, {'refresh_token': 'refresh-1'});
      expect(await tokens.read(), isNull);
    },
  );

  test(
    'postEventBatch sends {events: [...]} and reads rejected_events',
    () async {
      await signedInWith('jwt', 'r');
      http.on(
        'POST',
        '/events/batch',
        (_) => const FakeResponse(200, {
          'accepted': 1,
          'duplicates': 1,
          'rejected': 1,
          'rejected_events': [
            {'event_id': 'c', 'reason': 'no_access'},
          ],
        }),
      );
      final events = [
        {'event_id': 'a'},
        {'event_id': 'b'},
        {'event_id': 'c'},
      ];

      final result = await api.postEventBatch(events);

      expect(result.total, 3);
      expect(result.rejectedEvents.single.eventId, 'c');
      expect(result.rejectedEvents.single.reason, 'no_access');
      expect(http.requests.single.data, {'events': events});
      expect(http.requests.single.headers['Authorization'], 'Bearer jwt');
    },
  );

  test('no stored session means unauthorized, with no request', () async {
    await expectLater(api.me(), throwsA(isA<ApiException>()));
    expect(http.requests, isEmpty);
  });

  group('errors map to kinds', () {
    setUp(() => signedInWith('jwt', 'r'));

    for (final (status, kind) in [
      (403, ApiErrorKind.forbidden),
      (422, ApiErrorKind.validation),
      (429, ApiErrorKind.rateLimited),
      (503, ApiErrorKind.server),
      (404, ApiErrorKind.other),
    ]) {
      test('$status → ${kind.name}', () async {
        http.on('POST', '/events/batch', (_) => FakeResponse(status));
        await expectLater(
          api.postEventBatch(const []),
          throwsA(
            isA<ApiException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.statusCode, 'status', status),
          ),
        );
      });
    }

    test('no connection → network, and it is transient', () async {
      http.on('POST', '/events/batch', (_) => const FakeResponse.offline());
      await expectLater(
        api.postEventBatch(const []),
        throwsA(
          isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.network)
              .having((e) => e.isTransient, 'transient', isTrue),
        ),
      );
    });
  });
}
