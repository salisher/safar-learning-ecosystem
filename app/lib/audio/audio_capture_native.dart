import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_capture_service.dart';
import 'wav_encoder.dart';

AudioCaptureService createPlatformAudioCaptureImpl() =>
    _NativeAudioCaptureService();

class _NativeAudioCaptureService implements AudioCaptureService {
  static const _channel = MethodChannel('safar/audio_capture');

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    if (!_supported) return AudioPermissionStatus.unavailable;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted == true
          ? AudioPermissionStatus.granted
          : AudioPermissionStatus.denied;
    } on PlatformException {
      return AudioPermissionStatus.unavailable;
    } on MissingPluginException {
      return AudioPermissionStatus.unavailable;
    }
  }

  @override
  Future<void> startRecording() async {
    if (!_supported) {
      throw StateError('Audio recording is not available on this device.');
    }
    await _channel.invokeMethod<void>('startRecording');
  }

  @override
  Future<RecordedAudioClip> stopRecording() async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'stopRecording',
    );
    if (result == null || result['bytes'] is! Uint8List) {
      throw StateError('No audio was captured.');
    }
    return RecordedAudioClip(
      bytes: result['bytes']! as Uint8List,
      durationMs: (result['durationMs'] as num?)?.toInt() ?? 1000,
      contentType: whisperContentType,
      tempPath: result['tempPath'] as String?,
    );
  }

  @override
  Future<void> playClip(RecordedAudioClip clip) async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('playClip', clip.bytes);
  }

  @override
  Future<void> stopPlayback() async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('stopPlayback');
  }

  @override
  Future<void> discardClip(RecordedAudioClip clip) async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('discardClip', clip.tempPath);
  }
}
