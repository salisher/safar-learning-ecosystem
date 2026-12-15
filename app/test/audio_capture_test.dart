import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/audio/audio_capture_service.dart';
import 'package:safar/audio/wav_encoder.dart';
import 'package:safar/locale_controller.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

class _FakeAudioCapture implements AudioCaptureService {
  AudioPermissionStatus permission = AudioPermissionStatus.granted;
  int permissionRequests = 0;
  int playCount = 0;
  int discardCount = 0;
  bool recording = false;

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> startRecording() async {
    recording = true;
  }

  @override
  Future<RecordedAudioClip> stopRecording() async {
    recording = false;
    final wav = encodeMono16kWav(
      List<double>.filled(1600, 0.1),
      sourceSampleRate: 16000,
    );
    return RecordedAudioClip(
      bytes: wav,
      durationMs: 1200,
      contentType: whisperContentType,
      tempPath: '/tmp/fake_clip.wav',
    );
  }

  @override
  Future<void> playClip(RecordedAudioClip clip) async {
    playCount++;
  }

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> discardClip(RecordedAudioClip clip) async {
    discardCount++;
  }
}

void main() {
  test(
    'encodeMono16kWav builds valid 16 kHz mono WAV header and resamples',
    () {
      final wav = encodeMono16kWav(
        List<double>.filled(4800, 0.25),
        sourceSampleRate: 48000,
      );
      // 4800 samples at 48 kHz -> 1600 samples at 16 kHz -> 3200 PCM bytes + 44 header
      expect(wav.length, 44 + 3200);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      final bd = ByteData.sublistView(wav);
      expect(bd.getUint16(20, Endian.little), 1); // PCM
      expect(bd.getUint16(22, Endian.little), 1); // Mono
      expect(bd.getUint32(24, Endian.little), 16000); // 16 kHz
      expect(bd.getUint16(34, Endian.little), 16); // 16-bit
    },
  );

  for (final lostAttachResponse in [false, true]) {
    testWidgets(
      lostAttachResponse
          ? 'voice check recovers a lost attach response without uploading twice'
          : 'voice check records, plays back, retries upload with same clip key, and cleans temp file',
      (tester) async {
        final harness = AppHarness(signedIn: true);
        final capture = _FakeAudioCapture();
        harness.audioCapture = capture;

        const childId = 'child-audio-1';
        harness.serverChildren.add(childJson(childId, 'Demo Ayaan'));
        harness.http.on(
          'GET',
          '/children/$childId/today',
          (_) => const FakeResponse(200, {
            'child_id': childId,
            'phase': 'week1',
            'day_index': 1,
            'activities': ['stars_not_clouds'],
            'reoffer': <String>[],
            'finished_activities': <String>[],
            'assignments': <Object>[],
          }),
        );
        harness.http.on(
          'GET',
          '/children/$childId/audio-consent',
          (_) => const FakeResponse(200, {
            'child_id': childId,
            'audio_consent_active': true,
            'allowed_activities': ['speak_this_line'],
            'default_content_type': 'audio/wav',
            'max_bytes': 10485760,
            'max_duration_ms': 120000,
          }),
        );
        harness.http.on(
          'POST',
          '/sessions',
          (_) => const FakeResponse(201, {'id': 'sess-1'}),
        );
        harness.http.on(
          'POST',
          '/activity-runs',
          (_) => const FakeResponse(201, {'id': 'run-1'}),
        );

        final clipKeys = <String>[];
        var uploadAttempts = 0;
        var attachAttempts = 0;
        var transcriptChecks = 0;
        harness.http.on('GET', '/children/$childId/speech/media-1/transcript', (
          _,
        ) {
          transcriptChecks++;
          return transcriptChecks == 1
              ? const FakeResponse(200, {'status': 'pending', 'text': null})
              : const FakeResponse(200, {
                  'status': 'ready',
                  'text': 'The sun is bright today.',
                });
        });
        harness.http.on('POST', '/media/upload-url', (req) {
          final body = req.data as Map<String, dynamic>;
          clipKeys.add(body['clip_key'] as String);
          final alreadyAttached = lostAttachResponse && attachAttempts > 0;
          return FakeResponse(201, {
            'media_object_id': 'media-1',
            'upload_url': 'http://minio.test/audio/media-1',
            'storage_key': 'audio/media-1',
            'status': alreadyAttached ? 'attached' : 'pending',
            'already_attached': alreadyAttached,
            'content_type': 'audio/wav',
          });
        });
        harness.http.on('PUT', '/media/media-1/content', (_) {
          uploadAttempts++;
          if (!lostAttachResponse && uploadAttempts == 1) {
            return const FakeResponse(503, {'detail': 'storage busy'});
          }
          return const FakeResponse(200, {
            'media_object_id': 'media-1',
            'storage_key': 'audio/media-1',
            'byte_size': 3244,
            'content_type': 'audio/wav',
            'status': 'pending',
          });
        });
        harness.http.on('POST', '/media/media-1/attach', (_) {
          attachAttempts++;
          if (lostAttachResponse && attachAttempts == 1) {
            return const FakeResponse.offline();
          }
          return const FakeResponse(200, {
            'media_object_id': 'media-1',
            'child_id': childId,
            'activity_run_id': 'run-1',
            'kind': 'audio',
            'storage_key': 'audio/media-1',
            'clip_key': 'k1',
            'status': 'attached',
            'content_type': 'audio/wav',
            'byte_size': 3244,
            'duration_ms': 1200,
            'attached_at': '2026-12-14T12:00:00Z',
          });
        });

        await harness.pump(tester);
        // Select child to enter Home, then open Settings -> Debug Voice check
        await tester.tap(find.text('Demo Ayaan'));
        await harness.settle(tester);
        final settingsBtn = find.byKey(const Key('home-settings'));
        await tester.ensureVisible(settingsBtn);
        await tester.tap(settingsBtn);
        await harness.settle(tester);

        final voiceTile = find.byKey(const Key('settings-debug-voice-check'));
        await tester.ensureVisible(voiceTile);
        await tester.tap(voiceTile);
        await harness.settle(tester);

        await tester.tap(find.byKey(const Key('audio-record')));
        await harness.settle(tester);
        expect(find.byKey(const Key('audio-recording-status')), findsOneWidget);

        await tester.tap(find.byKey(const Key('audio-stop')));
        await harness.settle(tester);
        expect(find.byKey(const Key('audio-play')), findsOneWidget);

        await tester.tap(find.byKey(const Key('audio-play')));
        await harness.settle(tester);
        expect(capture.playCount, 1);

        await tester.tap(find.byKey(const Key('audio-upload')));
        await harness.settle(tester);
        final retryBtn = find.byKey(const Key('audio-retry-upload'));
        expect(retryBtn, findsOneWidget);
        expect(
          find.text(
            lostAttachResponse
                ? 'Couldn’t attach the recording. Please try again.'
                : 'Couldn’t upload the recording. Please try again.',
          ),
          findsOneWidget,
        );
        expect(capture.discardCount, 0);

        await tester.ensureVisible(retryBtn);
        await tester.tap(retryBtn);
        await harness.settle(tester);

        expect(find.byKey(const Key('audio-saved')), findsOneWidget);
        final check = find.byKey(const Key('speech-check-transcript'));
        await tester.ensureVisible(check);
        await tester.tap(check);
        await harness.settle(tester);
        expect(
          find.descendant(
            of: find.byKey(const Key('speech-transcript')),
            matching: find.text('The sun is bright today.'),
          ),
          findsOneWidget,
        );
        expect(clipKeys.length, 2);
        expect(clipKeys[0], clipKeys[1]);
        expect(uploadAttempts, lostAttachResponse ? 1 : 2);
        expect(attachAttempts, lostAttachResponse ? 2 : 1);
        expect(capture.discardCount, 1);

        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final copy = find.byKey(const Key('audio-copy-storage-key'));
        await tester.ensureVisible(copy);
        await tester.tap(copy);
        await harness.settle(tester);
        expect(copied, 'audio/media-1');
        expect(find.text('Storage key copied.'), findsOneWidget);
      },
    );
  }

  for (final consentCheckOffline in [false, true]) {
    testWidgets(
      consentCheckOffline
          ? 'an unavailable consent check offers retry before enabling recording'
          : 'audio consent off shows calm neutral skip without requesting microphone',
      (tester) async {
        final harness = AppHarness(signedIn: true);
        final capture = _FakeAudioCapture();
        harness.audioCapture = capture;

        const childId = 'child-audio-off';
        harness.serverChildren.add(childJson(childId, 'Demo Zoya'));
        harness.http.on(
          'GET',
          '/children/$childId/today',
          (_) => const FakeResponse(200, {
            'child_id': childId,
            'phase': 'week1',
            'day_index': 2,
            'activities': ['stars_not_clouds'],
            'reoffer': <String>[],
            'finished_activities': <String>[],
            'assignments': <Object>[],
          }),
        );
        var consentChecks = 0;
        harness.http.on('GET', '/children/$childId/audio-consent', (_) {
          consentChecks++;
          if (consentCheckOffline && consentChecks == 1) {
            return const FakeResponse.offline();
          }
          return const FakeResponse(200, {
            'child_id': childId,
            'audio_consent_active': false,
            'allowed_activities': ['speak_this_line'],
            'default_content_type': 'audio/wav',
            'max_bytes': 10485760,
            'max_duration_ms': 120000,
          });
        });

        await harness.pump(tester);
        await tester.tap(find.text('Demo Zoya'));
        await harness.settle(tester);
        final settingsBtn = find.byKey(const Key('home-settings'));
        await tester.ensureVisible(settingsBtn);
        await tester.tap(settingsBtn);
        await harness.settle(tester);

        final voiceTile = find.byKey(const Key('settings-debug-voice-check'));
        await tester.ensureVisible(voiceTile);
        await tester.tap(voiceTile);
        await harness.settle(tester);

        if (consentCheckOffline) {
          expect(find.byKey(const Key('audio-record')), findsNothing);
          expect(capture.permissionRequests, 0);
          await tester.tap(find.byKey(const Key('audio-retry-consent')));
          await harness.settle(tester);
          expect(consentChecks, 2);
        }
        expect(
          find.byKey(const Key('audio-unavailable-notice')),
          findsOneWidget,
        );
        expect(capture.permissionRequests, 0);
        await tester.tap(find.byKey(const Key('audio-skip')));
        await harness.settle(tester);
        expect(find.byKey(const Key('voice-check-skipped')), findsOneWidget);
      },
    );
  }

  testWidgets(
    'mid-upload 403 revocation discards local clip and switches to neutral skip',
    (tester) async {
      final harness = AppHarness(signedIn: true);
      final capture = _FakeAudioCapture();
      harness.audioCapture = capture;

      const childId = 'child-audio-revoke';
      harness.serverChildren.add(childJson(childId, 'Demo Bilal'));
      harness.http.on(
        'GET',
        '/children/$childId/today',
        (_) => const FakeResponse(200, {
          'child_id': childId,
          'phase': 'week1',
          'day_index': 1,
          'activities': ['stars_not_clouds'],
          'reoffer': <String>[],
          'finished_activities': <String>[],
          'assignments': <Object>[],
        }),
      );
      harness.http.on(
        'GET',
        '/children/$childId/audio-consent',
        (_) => const FakeResponse(200, {
          'child_id': childId,
          'audio_consent_active': true,
          'allowed_activities': ['speak_this_line'],
          'default_content_type': 'audio/wav',
          'max_bytes': 10485760,
          'max_duration_ms': 120000,
        }),
      );
      harness.http.on(
        'POST',
        '/sessions',
        (_) => const FakeResponse(201, {'id': 'sess-1'}),
      );
      harness.http.on(
        'POST',
        '/activity-runs',
        (_) => const FakeResponse(201, {'id': 'run-1'}),
      );
      harness.http.on(
        'POST',
        '/media/upload-url',
        (_) => const FakeResponse(403, {
          'detail': 'No active audio consent for this child',
        }),
      );

      await harness.pump(tester);
      await tester.tap(find.text('Demo Bilal'));
      await harness.settle(tester);
      final settingsBtn = find.byKey(const Key('home-settings'));
      await tester.ensureVisible(settingsBtn);
      await tester.tap(settingsBtn);
      await harness.settle(tester);

      final voiceTile = find.byKey(const Key('settings-debug-voice-check'));
      await tester.ensureVisible(voiceTile);
      await tester.tap(voiceTile);
      await harness.settle(tester);

      await tester.tap(find.byKey(const Key('audio-record')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('audio-stop')));
      await harness.settle(tester);
      await tester.tap(find.byKey(const Key('audio-upload')));
      await harness.settle(tester);

      expect(capture.discardCount, greaterThanOrEqualTo(1));
      expect(find.byKey(const Key('audio-unavailable-notice')), findsOneWidget);
      expect(find.byKey(const Key('audio-skip')), findsOneWidget);
    },
  );

  for (final lang in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'voice check renders cleanly at 2x text scale in ${lang.name}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final harness = AppHarness(signedIn: true);
        await harness.locale.set(lang);
        harness.audioCapture = _FakeAudioCapture();

        const childId = 'child-rtl';
        harness.serverChildren.add(childJson(childId, 'Demo Ayaan'));
        harness.http.on(
          'GET',
          '/children/$childId/today',
          (_) => const FakeResponse(200, {
            'child_id': childId,
            'phase': 'week1',
            'day_index': 1,
            'activities': ['stars_not_clouds'],
            'reoffer': <String>[],
            'finished_activities': <String>[],
            'assignments': <Object>[],
          }),
        );
        harness.http.on(
          'GET',
          '/children/$childId/audio-consent',
          (_) => const FakeResponse(200, {
            'child_id': childId,
            'audio_consent_active': true,
            'allowed_activities': ['speak_this_line'],
            'default_content_type': 'audio/wav',
            'max_bytes': 10485760,
            'max_duration_ms': 120000,
          }),
        );

        await harness.pump(tester);
        final childTile = find.text('Demo Ayaan');
        await tester.ensureVisible(childTile);
        await tester.tap(childTile);
        await harness.settle(tester);
        final settingsBtn = find.byKey(const Key('home-settings'));
        await tester.ensureVisible(settingsBtn);
        await tester.tap(settingsBtn);
        await harness.settle(tester);

        final voiceTile = find.byKey(const Key('settings-debug-voice-check'));
        await tester.ensureVisible(voiceTile);
        await tester.tap(voiceTile);
        await harness.settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('audio-capture-panel')), findsOneWidget);
        final expectedDir = lang == AppLanguage.urdu
            ? TextDirection.rtl
            : TextDirection.ltr;
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('audio-capture-panel'))),
          ),
          expectedDir,
        );
      },
    );
  }
}
