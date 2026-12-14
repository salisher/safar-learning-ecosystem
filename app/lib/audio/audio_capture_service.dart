import 'dart:typed_data';

import 'audio_capture_native.dart'
    if (dart.library.js_interop) 'audio_capture_web.dart'
    as impl;
import 'wav_encoder.dart';

enum AudioPermissionStatus { granted, denied, unavailable }

class RecordedAudioClip {
  const RecordedAudioClip({
    required this.bytes,
    required this.durationMs,
    this.contentType = whisperContentType,
    this.tempPath,
  });

  final Uint8List bytes;
  final int durationMs;
  final String contentType;
  final String? tempPath;
}

/// Platform-abstracted microphone recording and local clip playback service.
/// Temporary files / object URLs are always cleaned up via [discardClip].
abstract class AudioCaptureService {
  Future<AudioPermissionStatus> requestPermission();
  Future<void> startRecording();
  Future<RecordedAudioClip> stopRecording();
  Future<void> playClip(RecordedAudioClip clip);
  Future<void> stopPlayback();
  Future<void> discardClip(RecordedAudioClip clip);
}

AudioCaptureService createPlatformAudioCapture() =>
    impl.createPlatformAudioCaptureImpl();
