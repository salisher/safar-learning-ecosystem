import 'dart:async';
import 'dart:js_interop';

@JS('Audio')
extension type _Audio._(JSObject _) implements JSObject {
  external _Audio(String source);
  external set onended(JSFunction? callback);
  external set onerror(JSFunction? callback);
  external JSPromise<JSAny?> play();
  external void pause();
}

_Audio? _active;
Completer<void>? _completion;

Future<void> playWord(String word) =>
    playWordAsset('assets/which_word/$word.wav');

Future<void> playWordAsset(String asset) async {
  _stop();
  final audio = _Audio('assets/$asset');
  final completion = Completer<void>();
  _active = audio;
  _completion = completion;
  audio.onended = (() {
    if (_completion == completion) _stop();
  }).toJS;
  audio.onerror = (() {
    if (_completion == completion) _stop(StateError('Audio unavailable'));
  }).toJS;
  unawaited(
    audio.play().toDart.then<void>(
      (_) {},
      onError: (Object error) {
        if (_completion == completion) _stop(error);
      },
    ),
  );
  await completion.future;
}

Future<void> stopWord() async => _stop();

void _stop([Object? error]) {
  final audio = _active;
  final completion = _completion;
  _active = null;
  _completion = null;
  if (audio == null || completion == null) return;
  audio.onended = null;
  audio.onerror = null;
  audio.pause();
  if (error == null) {
    completion.complete();
  } else {
    completion.completeError(error);
  }
}
