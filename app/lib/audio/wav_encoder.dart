import 'dart:typed_data';

/// Universal Whisper-ready audio constants: 16 kHz mono 16-bit PCM WAV.
const int whisperSampleRateHz = 16000;
const String whisperContentType = 'audio/wav';

/// Resamples normalized mono PCM samples (`-1.0..1.0`) from [sourceSampleRate]
/// to 16 kHz mono 16-bit PCM and wraps them in a standard 44-byte RIFF/WAVE file.
Uint8List encodeMono16kWav(
  List<double> samples, {
  required int sourceSampleRate,
}) {
  final resampled = _resampleLinear(
    samples,
    sourceSampleRate: sourceSampleRate,
    targetSampleRate: whisperSampleRateHz,
  );
  final dataBytes = resampled.length * 2;
  final out = ByteData(44 + dataBytes);

  void writeAscii(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      out.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  writeAscii(0, 'RIFF');
  out.setUint32(4, 36 + dataBytes, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  out.setUint32(16, 16, Endian.little); // PCM header length
  out.setUint16(20, 1, Endian.little); // PCM format
  out.setUint16(22, 1, Endian.little); // Mono
  out.setUint32(24, whisperSampleRateHz, Endian.little);
  out.setUint32(28, whisperSampleRateHz * 2, Endian.little); // Byte rate
  out.setUint16(32, 2, Endian.little); // Block align
  out.setUint16(34, 16, Endian.little); // Bits per sample
  writeAscii(36, 'data');
  out.setUint32(40, dataBytes, Endian.little);

  var offset = 44;
  for (final sample in resampled) {
    final clamped = sample.clamp(-1.0, 1.0);
    final int16 = (clamped * 32767.0).round().clamp(-32768, 32767);
    out.setInt16(offset, int16, Endian.little);
    offset += 2;
  }
  return out.buffer.asUint8List();
}

List<double> _resampleLinear(
  List<double> input, {
  required int sourceSampleRate,
  required int targetSampleRate,
}) {
  if (input.isEmpty || sourceSampleRate <= 0) return const [];
  if (sourceSampleRate == targetSampleRate) return input;
  final ratio = sourceSampleRate / targetSampleRate;
  final outLength = (input.length / ratio).floor().clamp(1, input.length * 4);
  final output = List<double>.filled(outLength, 0.0);
  for (var i = 0; i < outLength; i++) {
    final pos = i * ratio;
    final left = pos.floor();
    final right = (left + 1).clamp(0, input.length - 1);
    final frac = pos - left;
    output[i] = input[left] * (1.0 - frac) + input[right] * frac;
  }
  return output;
}
