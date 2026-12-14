import 'dart:async';
import 'dart:js_interop';

import 'audio_capture_service.dart';
import 'wav_encoder.dart';

AudioCaptureService createPlatformAudioCaptureImpl() =>
    _WebAudioCaptureService();

@JS('navigator.mediaDevices')
external _MediaDevices? get _mediaDevices;

extension type _MediaDevices._(JSObject _) implements JSObject {
  external JSPromise<_MediaStream> getUserMedia(JSObject constraints);
}

extension type _MediaStream._(JSObject _) implements JSObject {
  external JSArray<_MediaStreamTrack> getTracks();
}

extension type _MediaStreamTrack._(JSObject _) implements JSObject {
  external void stop();
}

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external _AudioContext();
  external num get sampleRate;
  external JSObject get destination;
  external _MediaStreamSource createMediaStreamSource(_MediaStream stream);
  external _ScriptProcessor createScriptProcessor(
    int bufferSize,
    int inputChannels,
    int outputChannels,
  );
  external JSPromise<JSAny?> close();
}

extension type _MediaStreamSource._(JSObject _) implements JSObject {
  external void connect(JSObject destination);
  external void disconnect();
}

extension type _ScriptProcessor._(JSObject _) implements JSObject {
  external set onaudioprocess(JSFunction? callback);
  external void connect(JSObject destination);
  external void disconnect();
}

extension type _AudioProcessEvent._(JSObject _) implements JSObject {
  external _AudioBuffer get inputBuffer;
}

extension type _AudioBuffer._(JSObject _) implements JSObject {
  external JSFloat32Array getChannelData(int channel);
}

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external _Blob(JSArray<JSAny> parts, JSObject options);
}

@JS('URL')
extension type _Url._(JSObject _) implements JSObject {
  external static String createObjectURL(_Blob blob);
  external static void revokeObjectURL(String url);
}

@JS('Audio')
extension type _HtmlAudio._(JSObject _) implements JSObject {
  external _HtmlAudio(String src);
  external set onended(JSFunction? callback);
  external set onerror(JSFunction? callback);
  external JSPromise<JSAny?> play();
  external void pause();
}

class _WebAudioCaptureService implements AudioCaptureService {
  _MediaStream? _stream;
  _AudioContext? _context;
  _MediaStreamSource? _source;
  _ScriptProcessor? _processor;
  final List<double> _samples = <double>[];
  int _sourceSampleRate = 48000;
  DateTime? _startedAt;

  _HtmlAudio? _player;
  String? _activeBlobUrl;
  Completer<void>? _playCompleter;

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    final devices = _mediaDevices;
    if (devices == null) return AudioPermissionStatus.unavailable;
    try {
      final constraints = {'audio': true}.jsify()! as JSObject;
      final stream = await devices.getUserMedia(constraints).toDart;
      _stopTracks(stream);
      return AudioPermissionStatus.granted;
    } on Object {
      return AudioPermissionStatus.denied;
    }
  }

  @override
  Future<void> startRecording() async {
    final devices = _mediaDevices;
    if (devices == null) {
      throw StateError('Microphone unavailable in this browser.');
    }
    await stopPlayback();
    await _cleanupRecorder();

    final constraints = {'audio': true}.jsify()! as JSObject;
    final stream = await devices.getUserMedia(constraints).toDart;
    final context = _AudioContext();
    final source = context.createMediaStreamSource(stream);
    final processor = context.createScriptProcessor(4096, 1, 1);

    _samples.clear();
    _sourceSampleRate = context.sampleRate.round();
    _startedAt = DateTime.now();
    _stream = stream;
    _context = context;
    _source = source;
    _processor = processor;

    processor.onaudioprocess = ((_AudioProcessEvent event) {
      final channel = event.inputBuffer.getChannelData(0).toDart;
      for (var i = 0; i < channel.length; i++) {
        _samples.add(channel[i].toDouble());
      }
    }).toJS;

    source.connect(processor);
    processor.connect(context.destination);
  }

  @override
  Future<RecordedAudioClip> stopRecording() async {
    final started = _startedAt ?? DateTime.now();
    final durationMs = DateTime.now()
        .difference(started)
        .inMilliseconds
        .clamp(100, 120000);
    final captured = List<double>.from(_samples);
    final sampleRate = _sourceSampleRate;
    await _cleanupRecorder();
    if (captured.isEmpty) {
      throw StateError('No audio captured.');
    }
    final wav = encodeMono16kWav(captured, sourceSampleRate: sampleRate);
    return RecordedAudioClip(
      bytes: wav,
      durationMs: durationMs,
      contentType: whisperContentType,
    );
  }

  @override
  Future<void> playClip(RecordedAudioClip clip) async {
    await stopPlayback();
    final blob = _Blob(
      <JSAny>[clip.bytes.toJS].toJS,
      {'type': clip.contentType}.jsify()! as JSObject,
    );
    final url = _Url.createObjectURL(blob);
    final audio = _HtmlAudio(url);
    final completer = Completer<void>();
    _activeBlobUrl = url;
    _player = audio;
    _playCompleter = completer;

    audio.onended = (() {
      if (_playCompleter == completer) unawaited(stopPlayback());
    }).toJS;
    audio.onerror = (() {
      if (_playCompleter == completer) {
        unawaited(_stopPlaybackWithError(StateError('Playback failed')));
      }
    }).toJS;

    unawaited(
      audio.play().toDart.then<void>(
        (_) {},
        onError: (Object err) {
          if (_playCompleter == completer) {
            unawaited(_stopPlaybackWithError(err));
          }
        },
      ),
    );
    await completer.future;
  }

  @override
  Future<void> stopPlayback() => _stopPlaybackWithError(null);

  Future<void> _stopPlaybackWithError(Object? error) async {
    final audio = _player;
    final url = _activeBlobUrl;
    final completer = _playCompleter;
    _player = null;
    _activeBlobUrl = null;
    _playCompleter = null;
    if (audio != null) {
      audio.onended = null;
      audio.onerror = null;
      audio.pause();
    }
    if (url != null) {
      _Url.revokeObjectURL(url);
    }
    if (completer != null && !completer.isCompleted) {
      if (error == null) {
        completer.complete();
      } else {
        completer.completeError(error);
      }
    }
  }

  @override
  Future<void> discardClip(RecordedAudioClip clip) async {
    await stopPlayback();
  }

  Future<void> _cleanupRecorder() async {
    final processor = _processor;
    final source = _source;
    final context = _context;
    final stream = _stream;
    _processor = null;
    _source = null;
    _context = null;
    _stream = null;
    _samples.clear();
    if (processor != null) {
      processor.onaudioprocess = null;
      processor.disconnect();
    }
    if (source != null) {
      source.disconnect();
    }
    if (stream != null) {
      _stopTracks(stream);
    }
    if (context != null) {
      try {
        await context.close().toDart;
      } on Object {
        // Ignore already-closed AudioContext.
      }
    }
  }

  void _stopTracks(_MediaStream stream) {
    final tracks = stream.getTracks().toDart;
    for (final track in tracks) {
      track.stop();
    }
  }
}
