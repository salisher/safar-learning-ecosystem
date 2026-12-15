import 'auth/auth_controller.dart';
import 'onboarding/onboarding_store.dart';

/// Device-local navigation preferences. Only IDs and UI option keys go here.
/// Dashboard records and access checks still come from the API.
class DashboardPreferences {
  DashboardPreferences(this._auth, this._storage);

  final AuthController _auth;
  final OnboardingStore _storage;
  Future<void> _writes = Future.value();

  String? _key(String slot) {
    final user = _auth.user;
    if (_auth.status != AuthStatus.signedIn ||
        user == null ||
        !const {'admin', 'teacher', 'therapist'}.contains(user.role)) {
      return null;
    }
    return 'safar.dashboard.${user.role}.${user.id}.$slot';
  }

  Future<String?> read(String slot) async {
    final key = _key(slot);
    if (key == null) return null;
    try {
      await _writes;
      return await _storage.read(key);
    } on Exception {
      return null;
    }
  }

  Future<String?> readChoice(String slot, Set<String> choices) async {
    final value = await read(slot);
    return choices.contains(value) ? value : null;
  }

  Future<void> write(String slot, String? value) {
    final key = _key(slot);
    if (key == null) return Future.value();
    // Keep rapid selections in order even if storage completes asynchronously.
    return _writes = _writes.then((_) async {
      try {
        if (value == null) {
          await _storage.delete(key);
        } else {
          await _storage.write(key, value);
        }
      } on Exception {
        // A storage failure should not interrupt the dashboard.
      }
    });
  }
}
