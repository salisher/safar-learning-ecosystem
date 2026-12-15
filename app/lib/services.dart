import 'package:flutter/widgets.dart';

import 'api/api_client.dart';
import 'audio/audio_capture_service.dart';
import 'auth/auth_controller.dart';
import 'children_controller.dart';
import 'comfort_controller.dart';
import 'dashboard_preferences.dart';
import 'events/event_queue.dart';
import 'locale_controller.dart';
import 'onboarding/onboarding_store.dart';

/// The app's long-lived objects, made once in `main` (or a test) and handed down the
/// tree. No state-management package: these are plain `ChangeNotifier`s.
class Services {
  Services({
    required this.api,
    required this.auth,
    required this.locale,
    required this.queue,
    required this.children,
    required this.onboardingStore,
    ComfortController? comfort,
    AudioCaptureService? audioCapture,
  }) : comfort = comfort ?? ComfortController(store: MemoryComfortStore()),
       audioCapture = audioCapture ?? createPlatformAudioCapture();

  final ApiClient api;
  final AuthController auth;
  final LocaleController locale;

  /// The offline queue. Some widget tests omit it.
  final EventQueue? queue;
  final ChildrenController children;
  final OnboardingStore onboardingStore;
  final ComfortController comfort;
  final AudioCaptureService audioCapture;
  late final dashboardPreferences = DashboardPreferences(auth, onboardingStore);
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final Services services;

  static Services of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServicesScope>()!.services;

  static Services? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServicesScope>()?.services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      services != oldWidget.services;
}
