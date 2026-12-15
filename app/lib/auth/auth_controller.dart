import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'token_store.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// Sign-in state. The tokens only ever live in [TokenStore], and only [ApiClient]
/// reads or writes them.
class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.tokenStore});

  final ApiClient api;
  final TokenStore tokenStore;

  AuthStatus _status = AuthStatus.unknown;
  CurrentUser? _user;
  int _restoreAttempt = 0;

  AuthStatus get status => _status;
  CurrentUser? get user => _user;

  /// Role routing requires a current account response. Keep tokens on network
  /// failure so the user can retry without requesting another OTP.
  Future<void> restore() async {
    final attempt = ++_restoreAttempt;
    final tokens = await tokenStore.read();
    if (attempt != _restoreAttempt) return;
    if (tokens == null) {
      _user = null;
      _set(AuthStatus.signedOut);
      return;
    }
    try {
      final user = await api.me();
      if (attempt != _restoreAttempt) return;
      _user = user;
      _set(AuthStatus.signedIn);
    } on ApiException catch (e) {
      final ended =
          e.kind == ApiErrorKind.unauthorized &&
          await tokenStore.read() == null;
      if (attempt != _restoreAttempt) return;
      _user = null;
      if (ended) {
        // The refresh was refused too, so the session is over.
        _user = null;
        _set(AuthStatus.signedOut);
      } else {
        _set(AuthStatus.signedIn);
      }
    }
  }

  Future<OtpRequestResult> requestCode(String phone) => api.requestOtp(phone);

  Future<void> verifyCode(String phone, String code) async {
    final attempt = ++_restoreAttempt;
    await api.verifyOtp(phone, code); // saves the tokens
    if (attempt != _restoreAttempt) return;
    try {
      final user = await api.me();
      if (attempt != _restoreAttempt) return;
      _user = user;
    } on ApiException {
      final tokens = await tokenStore.read();
      if (attempt != _restoreAttempt) return;
      _user = null;
      if (tokens == null) {
        _set(AuthStatus.signedOut);
        return;
      }
    }
    _set(AuthStatus.signedIn);
  }

  /// Signs out: revokes the refresh token on the server (best effort) and clears
  /// the tokens. Queued events stay queued and send after the next sign-in.
  Future<void> signOut() async {
    _restoreAttempt++;
    final logout = api.logout();
    _user = null;
    _set(AuthStatus.signedOut);
    await logout;
  }

  /// The server refused the refresh token, so the session is over; [ApiClient] has
  /// already cleared the tokens.
  void handleSessionEnded() {
    _restoreAttempt++;
    if (_status != AuthStatus.signedOut) {
      _user = null;
      _set(AuthStatus.signedOut);
    }
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
