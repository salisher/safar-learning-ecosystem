import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'api/api_client.dart';
import 'app.dart';
import 'auth/auth_controller.dart';
import 'auth/token_store.dart';
import 'children_controller.dart';
import 'comfort_controller.dart';
import 'config.dart';
import 'events/browser_event_store.dart';
import 'events/event_queue.dart';
import 'events/event_store.dart';
import 'locale_controller.dart';
import 'onboarding/onboarding_store.dart';
import 'services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await createServices(AppConfig.fromEnvironment());
  runApp(SafarApp(services: services));
}

/// Builds the app's services. Shared by `main` and the integration test.
Future<Services> createServices(
  AppConfig config, {
  TokenStore? tokenStore,
  LanguageStore? languageStore,
  OnboardingStore? onboardingStore,
  ComfortStore? comfortStore,
  String? queueDbPath,
}) async {
  final tokens = tokenStore ?? SecureTokenStore();
  late final AuthController auth;
  final api = ApiClient(
    baseUrl: config.apiBaseUrl,
    tokenStore: tokens,
    onSessionEnded: () => auth.handleSessionEnded(),
  );
  auth = AuthController(api: api, tokenStore: tokens);
  final locale = LocaleController(
    store: languageStore ?? const SecureLanguageStore(),
  );
  await locale.load();
  final comfort = ComfortController(
    store: comfortStore ?? const SecureComfortStore(),
  );
  await comfort.load();
  final children = ChildrenController(api: api);
  final onboarding = onboardingStore ?? SecureOnboardingStore();

  connectSession(auth, children, onboarding);

  final store = kIsWeb
      ? BrowserEventStore()
      : await EventStore.open(
          queueDbPath ?? p.join(await getDatabasesPath(), 'event_queue.db'),
        );
  final queue = EventQueue(store: store, send: api.postEventBatch);
  auth.addListener(() {
    if (auth.status == AuthStatus.signedIn && auth.user?.role == 'guardian') {
      queue.start();
    } else {
      queue.stop();
    }
  });
  await queue.refreshCounts();

  await auth.restore();
  return Services(
    api: api,
    auth: auth,
    locale: locale,
    queue: queue,
    children: children,
    onboardingStore: onboarding,
    comfort: comfort,
  );
}

/// Signing in loads the children; signing out forgets them, along with any
/// onboarding draft (it holds a child's name and date of birth).
void connectSession(
  AuthController auth,
  ChildrenController children,
  OnboardingStore onboarding,
) {
  var lastSession = (auth.status, auth.user?.id, auth.user?.role);
  auth.addListener(() {
    final user = auth.user;
    final session = (auth.status, user?.id, user?.role);
    if (session == lastSession) return;
    lastSession = session;
    children.clear();
    if (session.$1 == AuthStatus.signedIn && user?.role == 'guardian') {
      unawaited(children.refresh());
    } else if (session.$1 == AuthStatus.signedOut) {
      unawaited(onboarding.clearAll());
    }
  });
}
