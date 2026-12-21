import 'package:flutter/foundation.dart';

/// Build-time configuration.
///
/// The backend URL comes from `--dart-define=API_BASE_URL=...`. Without it, a debug
/// build points at a backend on the development machine: `10.0.2.2` is the host's
/// loopback as seen from the Android emulator, and `localhost` works for the web build.
class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  final String apiBaseUrl;

  static const _configuredSchoolMinimum = int.fromEnvironment(
    'SCHOOL_SEARCH_MIN_LENGTH',
    defaultValue: 3,
  );
  static const schoolSearchMinLength = _configuredSchoolMinimum < 3
      ? 3
      : _configuredSchoolMinimum;
  static const schoolDisplayLimit = 20;

  static const _fromEnvironment = String.fromEnvironment('API_BASE_URL');
  static const _devPort = String.fromEnvironment(
    'API_DEV_PORT',
    defaultValue: '8000',
  );

  factory AppConfig.fromEnvironment() {
    if (_fromEnvironment.isNotEmpty) {
      return const AppConfig(apiBaseUrl: _fromEnvironment);
    }
    final host = kIsWeb ? 'localhost' : '10.0.2.2';
    return AppConfig(apiBaseUrl: 'http://$host:$_devPort');
  }

  /// Development codes from `POST /auth/otp/request` are shown only in debug builds.
  static bool get showDevCode => kDebugMode;
}
