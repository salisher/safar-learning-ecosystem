import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/api_client.dart';
import 'package:safar/app.dart';
import 'package:safar/audio/audio_capture_service.dart';
import 'package:safar/auth/auth_controller.dart';
import 'package:safar/auth/token_store.dart';
import 'package:safar/children_controller.dart';
import 'package:safar/comfort_controller.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/main.dart';
import 'package:safar/onboarding/onboarding_store.dart';
import 'package:safar/services.dart';

import 'fake_http.dart';

const userId = '7d0f7c38-7c4b-4bd4-9c7e-8f2b0f0a1a11';
const userPhone = '+923001234567';

const meJson = {
  'id': userId,
  'role': 'guardian',
  'phone': userPhone,
  'name': null,
  'guardian_id': null,
  'is_active': true,
};

/// Mirrors the backend's option lists (backend/app/onboarding/options.py).
const optionsJson = {
  'areas': [
    'karachi',
    'lahore',
    'islamabad',
    'rawalpindi',
    'faisalabad',
    'multan',
    'peshawar',
    'quetta',
    'other',
  ],
  'relationships': ['mother', 'father', 'guardian', 'teacher'],
  'grades': [
    'playgroup',
    'nursery',
    'prep',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
  ],
  'languages': ['urdu', 'english', 'punjabi', 'pashto', 'sindhi', 'other'],
  'genders': ['male', 'female', 'other', 'prefer_not_to_say'],
  'avatars': ['fox', 'owl', 'panda', 'robot', 'star'],
  'schools': [
    {
      'id': 'a1b2c3d4-0000-4000-8000-000000000001',
      'name': 'City School',
      'area': 'lahore',
    },
    {
      'id': 'a1b2c3d4-0000-4000-8000-000000000002',
      'name': 'Beaconhouse',
      'area': 'karachi',
    },
  ],
};

Map<String, dynamic> childJson(String id, String name, {String? avatar}) => {
  'id': id,
  'name': name,
  'date_of_birth': '2018-05-01',
  'age_band': '8_10',
  'avatar': avatar,
  'schooling': 'home_school',
  'home_languages': ['urdu'],
};

/// The whole app over a fake backend, with in-memory stores.
class AppHarness {
  AppHarness({
    bool signedIn = false,
    this.publicRequestTimeout = const Duration(seconds: 25),
  }) {
    api = ApiClient(
      baseUrl: 'http://backend.test',
      tokenStore: tokens,
      onSessionEnded: () => auth.handleSessionEnded(),
      dio: Dio()..httpClientAdapter = http,
      publicRequestTimeout: publicRequestTimeout,
    );
    auth = AuthController(api: api, tokenStore: tokens);
    children = ChildrenController(api: api);
    connectSession(auth, children, onboardingStore);
    if (signedIn) {
      tokens.write(
        const StoredTokens(accessToken: 'jwt', refreshToken: 'refresh-1'),
      );
    }
    http
      ..on(
        'POST',
        '/auth/otp/request',
        (_) => const FakeResponse(200, {'sent': true, 'dev_code': '654321'}),
      )
      ..on('POST', '/auth/otp/verify', (r) {
        final code = (r.data as Map)['code'];
        return code == '654321'
            ? const FakeResponse(200, {
                'access_token': 'jwt',
                'token_type': 'bearer',
                'refresh_token': 'refresh-1',
                'expires_in': 604800,
                'user_id': userId,
                'role': 'guardian',
              })
            : const FakeResponse(401, {'detail': 'wrong code'});
      })
      ..on('GET', '/auth/me', (_) => const FakeResponse(200, meJson))
      ..on('POST', '/auth/logout', (_) => const FakeResponse(204))
      ..on('GET', '/me/children', (_) => FakeResponse(200, serverChildren))
      ..on('GET', '/me/guardian-profile', (_) {
        final profile = serverGuardian;
        return profile == null
            ? const FakeResponse(404)
            : FakeResponse(200, profile);
      })
      ..on('GET', '/onboarding/options', (r) {
        final q = (r.query['q'] as String?)?.toLowerCase();
        final schools = [
          for (final s in optionsJson['schools']! as List)
            if (q != null &&
                q.length >= 3 &&
                (s as Map)['name'].toString().toLowerCase().contains(q))
              s,
        ];
        return FakeResponse(200, {...optionsJson, 'schools': schools});
      })
      ..on('POST', '/onboarding', (r) {
        onboardingBodies.add(Map<String, dynamic>.from(r.data as Map));
        final reply = onboardingReply;
        if (reply != null) return reply;
        final body = r.data as Map;
        serverGuardian ??= {
          'name': body['guardian_name'],
          'relationship': body['guardian_relationship'],
        };
        final id =
            'c0000000-0000-4000-8000-00000000000${serverChildren.length + 1}';
        serverChildren.add(
          childJson(
            id,
            body['child_name'] as String,
            avatar: body['avatar'] as String?,
          ),
        );
        return FakeResponse(200, {
          'guardian_id': 'g0000000-0000-4000-8000-000000000001',
          'child_id': id,
          'age_band': '8_10',
        });
      });
  }

  final http = FakeHttpAdapter();
  final Duration publicRequestTimeout;
  final tokens = MemoryTokenStore();
  final languages = MemoryLanguageStore();
  final comfortStore = MemoryComfortStore();
  final onboardingStore = MemoryOnboardingStore();
  late final ApiClient api;
  late final AuthController auth;
  late final ChildrenController children;
  late final LocaleController locale = LocaleController(store: languages);
  late final ComfortController comfort = ComfortController(store: comfortStore);

  /// What `GET /me/children` returns.
  final serverChildren = <Map<String, dynamic>>[];
  Map<String, dynamic>? serverGuardian;
  EventQueue? queue;
  AudioCaptureService? audioCapture;

  /// Every `POST /onboarding` body.
  final onboardingBodies = <Map<String, dynamic>>[];

  /// If set, `POST /onboarding` answers with this instead of succeeding.
  FakeResponse? onboardingReply;

  Services get services => Services(
    api: api,
    auth: auth,
    locale: locale,
    queue: queue,
    children: children,
    onboardingStore: onboardingStore,
    comfort: comfort,
    audioCapture: audioCapture,
  );

  Future<void> pump(WidgetTester tester) async {
    await tester.runAsync(auth.restore);
    await tester.pumpWidget(SafarApp(services: services));
    await settle(tester);
  }

  /// pumpAndSettle, plus a few real-time turns for async storage and HTTP.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }
}
