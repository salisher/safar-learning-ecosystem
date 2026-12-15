import 'package:flutter/foundation.dart';

import 'api/api_client.dart';
import 'api/models.dart';

enum ChildrenStatus { idle, loading, loaded, failed }

/// The signed-in user's children (`GET /me/children`) and which one is playing.
class ChildrenController extends ChangeNotifier {
  ChildrenController({required this.api});

  final ApiClient api;

  ChildrenStatus status = ChildrenStatus.idle;
  List<ChildSummary> children = const [];
  ApiErrorKind? error;
  ChildSummary? _playing;
  int _request = 0;

  ChildSummary? get playing => _playing;

  Future<void> refresh() async {
    final request = ++_request;
    status = ChildrenStatus.loading;
    error = null;
    notifyListeners();
    try {
      final result = await api.myChildren();
      if (request != _request) return;
      children = result;
      status = ChildrenStatus.loaded;
      if (_playing != null) {
        final matching = children.where((c) => c.id == _playing!.id);
        _playing = matching.isEmpty ? null : matching.first;
      }
    } on ApiException catch (e) {
      if (request != _request) return;
      status = ChildrenStatus.failed;
      error = e.kind;
    }
    notifyListeners();
  }

  void play(ChildSummary child) {
    _playing = child;
    notifyListeners();
  }

  void stopPlaying() {
    _playing = null;
    notifyListeners();
  }

  /// On sign-out.
  void clear() {
    _request++;
    status = ChildrenStatus.idle;
    children = const [];
    _playing = null;
    error = null;
    notifyListeners();
  }
}
