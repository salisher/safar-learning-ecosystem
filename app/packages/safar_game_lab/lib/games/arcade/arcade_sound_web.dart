import 'dart:async';
import 'dart:js_interop';

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external _AudioContext();
  external double get currentTime;
  external JSObject get destination;
  external _Oscillator createOscillator();
  external _Gain createGain();
  external JSPromise<JSAny?> resume();
  external JSPromise<JSAny?> close();
}

extension type _Parameter._(JSObject _) implements JSObject {
  external void setValueAtTime(double value, double time);
  external void exponentialRampToValueAtTime(double value, double time);
}

extension type _Gain._(JSObject _) implements JSObject {
  external _Parameter get gain;
  external void connect(JSObject sink);
}

extension type _Oscillator._(JSObject _) implements JSObject {
  external _Parameter get frequency;
  external void connect(JSObject sink);
  external void start(double time);
  external void stop(double time);
}

class ArcadeSound {
  _AudioContext? _audio;

  void enable() => unawaited(_enable());

  Future<void> _enable() async {
    try {
      final audio = _audio ??= _AudioContext();
      await audio.resume().toDart;
      if (_audio == audio) play();
    } catch (_) {
      // A browser can block audio or lack Web Audio support.
    }
  }

  void play() {
    final audio = _audio;
    if (audio == null) return;
    try {
      final start = audio.currentTime;
      final oscillator = audio.createOscillator();
      final envelope = audio.createGain();
      oscillator.frequency.setValueAtTime(523.25, start);
      oscillator.frequency.setValueAtTime(783.99, start + .08);
      envelope.gain.setValueAtTime(.0001, start);
      envelope.gain.exponentialRampToValueAtTime(.095, start + .025);
      envelope.gain.exponentialRampToValueAtTime(.0001, start + .23);
      oscillator.connect(envelope);
      envelope.connect(audio.destination);
      oscillator.start(start);
      oscillator.stop(start + .24);
    } catch (_) {
      // Audio feedback is optional.
    }
  }

  void dispose() {
    final audio = _audio;
    _audio = null;
    if (audio != null) unawaited(_close(audio));
  }

  Future<void> _close(_AudioContext audio) async {
    try {
      await audio.close().toDart;
    } catch (_) {
      // The browser may have closed the audio context already.
    }
  }
}
