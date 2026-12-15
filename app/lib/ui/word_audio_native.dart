import 'package:flutter/services.dart';

const _channel = MethodChannel('safar/word_audio');

Future<void> playWord(String word) =>
    playWordAsset('assets/which_word/$word.wav');
Future<void> playWordAsset(String asset) =>
    _channel.invokeMethod<void>('play', asset);

Future<void> stopWord() => _channel.invokeMethod<void>('stop');
