import 'dart:async';

import 'package:flutter/services.dart';

class ArcadeSound {
  void enable() => play();

  void play() => unawaited(_play());

  Future<void> _play() async {
    try {
      await SystemSound.play(SystemSoundType.click);
    } on PlatformException {
      // Some devices expose no system feedback sound.
    } on MissingPluginException {
      // The game remains playable without device audio.
    }
  }

  void dispose() {}
}
