import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persisted presentation and sound comfort preferences (F4, PRD FR-20).
/// Kept separate from skill scores (comfort is never a score).
class ComfortPreferences {
  const ComfortPreferences({
    this.calmMode = false,
    this.reducedMotion = false,
    this.largeText = false,
    this.soundEnabled = true,
  });

  final bool calmMode;
  final bool reducedMotion;
  final bool largeText;
  final bool soundEnabled;

  ComfortPreferences copyWith({
    bool? calmMode,
    bool? reducedMotion,
    bool? largeText,
    bool? soundEnabled,
  }) => ComfortPreferences(
    calmMode: calmMode ?? this.calmMode,
    reducedMotion: reducedMotion ?? this.reducedMotion,
    largeText: largeText ?? this.largeText,
    soundEnabled: soundEnabled ?? this.soundEnabled,
  );

  Map<String, dynamic> toJson() => {
    'calm_mode': calmMode,
    'reduced_motion': reducedMotion,
    'large_text': largeText,
    'sound_enabled': soundEnabled,
  };

  factory ComfortPreferences.fromJson(Map<String, dynamic> json) =>
      ComfortPreferences(
        calmMode: json['calm_mode'] as bool? ?? false,
        reducedMotion: json['reduced_motion'] as bool? ?? false,
        largeText: json['large_text'] as bool? ?? false,
        soundEnabled: json['sound_enabled'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) =>
      other is ComfortPreferences &&
      other.calmMode == calmMode &&
      other.reducedMotion == reducedMotion &&
      other.largeText == largeText &&
      other.soundEnabled == soundEnabled;

  @override
  int get hashCode =>
      Object.hash(calmMode, reducedMotion, largeText, soundEnabled);
}

abstract class ComfortStore {
  Future<String?> read();
  Future<void> write(String value);
}

class SecureComfortStore implements ComfortStore {
  const SecureComfortStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'safar.comfort_prefs';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}

class MemoryComfortStore implements ComfortStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}

class ComfortController extends ChangeNotifier {
  ComfortController({
    required this.store,
    ComfortPreferences initial = const ComfortPreferences(),
  }) : _prefs = initial;

  final ComfortStore store;
  ComfortPreferences _prefs;

  ComfortPreferences get prefs => _prefs;

  Future<void> load() async {
    final raw = await store.read();
    if (raw != null) {
      try {
        _prefs = ComfortPreferences.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } on Object {
        _prefs = const ComfortPreferences();
      }
    }
    notifyListeners();
  }

  Future<void> update(ComfortPreferences next) async {
    if (next == _prefs) return;
    _prefs = next;
    notifyListeners();
    await store.write(jsonEncode(next.toJson()));
  }

  Future<void> setCalmMode(bool value) =>
      update(_prefs.copyWith(calmMode: value));

  Future<void> setReducedMotion(bool value) =>
      update(_prefs.copyWith(reducedMotion: value));

  Future<void> setLargeText(bool value) =>
      update(_prefs.copyWith(largeText: value));

  Future<void> setSoundEnabled(bool value) =>
      update(_prefs.copyWith(soundEnabled: value));
}
