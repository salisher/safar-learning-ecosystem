// Foundations slice on the host (no device), against a real local backend:
//
//   flutter test test_e2e --dart-define=E2E_API_BASE_URL=http://127.0.0.1:8000
//
// Same flow as the device test (integration_test/foundations_flow.dart): the real
// screens, API client and SQLite queue (through sqflite's FFI backend), talking to the
// real backend and Postgres. What it can't cover: Android secure storage (an in-memory
// token store stands in) and the Android build itself. Skipped unless the URL is set,
// so `flutter test` never needs a backend.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:safar/auth/token_store.dart';
import 'package:safar/comfort_controller.dart';
import 'package:safar/config.dart';
import 'package:safar/comfort_controller.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/main.dart';
import 'package:safar/onboarding/onboarding_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../integration_test/foundations_flow.dart';

const _baseUrl = String.fromEnvironment('E2E_API_BASE_URL');

void main() {
  testWidgets(
    'host: login, onboard a test child, queue and sync events',
    (tester) async {
      // flutter_test answers every real HTTP request with 400 unless this is lifted.
      HttpOverrides.global = null;
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;

      final services = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('safar_e2e');
        return createServices(
          const AppConfig(apiBaseUrl: _baseUrl),
          tokenStore: MemoryTokenStore(),
          languageStore: MemoryLanguageStore(),
          comfortStore: MemoryComfortStore(),
          onboardingStore: MemoryOnboardingStore(),
          comfortStore: MemoryComfortStore(),
          queueDbPath: p.join(dir.path, 'queue.db'),
        );
      }))!;

      await runFoundationsFlow(tester, services);
      await tester.runAsync(services.queue!.store.close);
    },
    skip: _baseUrl.isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
