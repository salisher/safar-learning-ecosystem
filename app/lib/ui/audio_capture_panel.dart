import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../audio/audio_capture_service.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

enum _CaptureStage {
  checkingConsent,
  consentCheckFailed,
  consentOff,
  micDenied,
  micUnavailable,
  ready,
  recording,
  recorded,
  uploading,
  uploadFailed,
  saved,
}

enum _SaveStep { prepare, upload, attach }

/// Reusable consent-checked voice capture & upload widget for speaking games (F05).
///
/// Checks live server-side audio consent before touching the microphone, offers a
/// calm neutral skip path when consent or microphone access is unavailable, reuses
/// [clipKey] across upload retries so no duplicate attachments are created, and
/// discards temporary local clips immediately after upload, re-record, or skip.
class AudioCapturePanel extends StatefulWidget {
  const AudioCapturePanel({
    super.key,
    required this.childId,
    required this.clipKey,
    required this.promptText,
    required this.onAttached,
    required this.onSkipped,
    this.activityRunId,
    this.ensureActivityRunId,
    this.initialConsentActive,
  });

  final String childId;
  final String clipKey;
  final String promptText;
  final ValueChanged<MediaAttachment> onAttached;
  final VoidCallback onSkipped;
  final String? activityRunId;
  final Future<String> Function()? ensureActivityRunId;
  final bool? initialConsentActive;

  @override
  State<AudioCapturePanel> createState() => _AudioCapturePanelState();
}

class _AudioCapturePanelState extends State<AudioCapturePanel> {
  _CaptureStage _stage = _CaptureStage.checkingConsent;
  RecordedAudioClip? _clip;
  MediaAttachment? _attachment;
  String? _resolvedRunId;
  bool _playing = false;
  String? _error;
  _SaveStep _saveStep = _SaveStep.prepare;
  bool _initialized = false;
  late AudioCaptureService _capture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _capture = ServicesScope.of(context).audioCapture;
    if (!_initialized) {
      _initialized = true;
      _resolvedRunId = widget.activityRunId;
      if (widget.initialConsentActive != null) {
        _stage = widget.initialConsentActive!
            ? _CaptureStage.ready
            : _CaptureStage.consentOff;
      } else {
        unawaited(_checkConsent());
      }
    }
  }

  @override
  void dispose() {
    final clip = _clip;
    _clip = null;
    if (clip != null) {
      unawaited(_capture.discardClip(clip));
    } else {
      unawaited(_capture.stopPlayback());
    }
    super.dispose();
  }

  Future<void> _checkConsent() async {
    setState(() {
      _stage = _CaptureStage.checkingConsent;
      _error = null;
    });
    try {
      final status = await ServicesScope.of(context).api
          .audioConsentStatus(widget.childId);
      if (!mounted) return;
      setState(() {
        _stage = status.audioConsentActive
            ? _CaptureStage.ready
            : _CaptureStage.consentOff;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(
        () => _stage = e is ApiException && e.statusCode == 403
            ? _CaptureStage.consentOff
            : _CaptureStage.consentCheckFailed,
      );
    }
  }

  Future<void> _discardCurrentClip() async {
    final clip = _clip;
    _clip = null;
    if (clip != null) {
      await _capture.discardClip(clip);
    }
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _startRecording() async {
    await _discardCurrentClip();
    if (!mounted) return;
    setState(() => _error = null);
    try {
      final perm = await _capture.requestPermission();
      if (!mounted) return;
      if (perm != AudioPermissionStatus.granted) {
        setState(
          () => _stage = perm == AudioPermissionStatus.denied
              ? _CaptureStage.micDenied
              : _CaptureStage.micUnavailable,
        );
        return;
      }
      await _capture.startRecording();
      if (!mounted) return;
      setState(() => _stage = _CaptureStage.recording);
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = AppLocalizations.of(context).audioRecordingFailed;
        _stage = _CaptureStage.ready;
      });
    }
  }

  Future<void> _stopRecording() async {
    try {
      final clip = await _capture.stopRecording();
      if (!mounted) {
        await _capture.discardClip(clip);
        return;
      }
      setState(() {
        _clip = clip;
        _stage = _CaptureStage.recorded;
        _error = null;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = AppLocalizations.of(context).audioRecordingFailed;
        _stage = _CaptureStage.ready;
      });
    }
  }

  Future<void> _togglePlayback() async {
    final clip = _clip;
    if (clip == null) return;
    if (_playing) {
      await _capture.stopPlayback();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() {
      _playing = true;
      if (_stage == _CaptureStage.recorded) _error = null;
    });
    try {
      await _capture.playClip(clip);
    } on Object {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).audioPlaybackFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _upload() async {
    final clip = _clip;
    if (clip == null || _stage == _CaptureStage.uploading) return;
    setState(() {
      _stage = _CaptureStage.uploading;
      _saveStep = _SaveStep.prepare;
      _error = null;
    });
    final api = ServicesScope.of(context).api;
    try {
      if (_playing) {
        await _capture.stopPlayback();
        if (!mounted) return;
        setState(() => _playing = false);
      }
      final runId =
          _resolvedRunId ??
          (widget.ensureActivityRunId != null
              ? await widget.ensureActivityRunId!()
              : null);
      if (runId == null) {
        throw StateError('Missing activity run for audio attachment');
      }
      _resolvedRunId = runId;

      final ticket = await api.requestMediaUploadUrl(
        childId: widget.childId,
        activityRunId: runId,
        clipKey: widget.clipKey,
        contentType: clip.contentType,
      );
      if (!mounted) return;
      if (!ticket.alreadyAttached) {
        setState(() => _saveStep = _SaveStep.upload);
        await api.uploadMediaContent(
          ticket.mediaObjectId,
          bytes: clip.bytes,
          contentType: clip.contentType,
        );
        if (!mounted) return;
      }
      setState(() => _saveStep = _SaveStep.attach);
      final attached = await api.attachMediaObject(
        ticket.mediaObjectId,
        durationMs: clip.durationMs,
      );
      await _discardCurrentClip();
      if (!mounted) return;
      setState(() {
        _attachment = attached;
        _stage = _CaptureStage.saved;
      });
      widget.onAttached(attached);
    } on Object catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 403) {
        // Consent was turned off or revoked mid-flow: purge local clip and offer neutral skip.
        await _discardCurrentClip();
        if (!mounted) return;
        setState(() {
          _stage = _CaptureStage.consentOff;
          _error = null;
        });
        return;
      }
      setState(() => _stage = _CaptureStage.uploadFailed);
    }
  }

  Future<void> _skip() async {
    await _discardCurrentClip();
    if (mounted) widget.onSkipped();
  }

  Future<void> _copyStorageKey(String key) async {
    final l10n = AppLocalizations.of(context);
    var feedback = l10n.audioStorageKeyCopied;
    try {
      await Clipboard.setData(ClipboardData(text: key));
    } on PlatformException {
      feedback = l10n.audioStorageKeyCopyFailed;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(feedback)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafarPanel(
      key: const Key('audio-capture-panel'),
      color: SafarColors.ivory,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.promptText,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          if (_stage == _CaptureStage.checkingConsent)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(
                  semanticsLabel: l10n.loadingLabel,
                ),
              ),
            )
          else if (_stage == _CaptureStage.consentCheckFailed) ...[
            SafarNotice(l10n.audioConsentCheckFailed, error: true),
            const SizedBox(height: 12),
            BigButton(
              key: const Key('audio-retry-consent'),
              label: l10n.tryAgain,
              onPressed: _checkConsent,
            ),
            TextButton(
              key: const Key('audio-skip'),
              onPressed: _skip,
              child: Text(l10n.audioSkipNeutral),
            ),
          ] else if (_stage == _CaptureStage.consentOff ||
              _stage == _CaptureStage.micDenied ||
              _stage == _CaptureStage.micUnavailable) ...[
            SafarNotice(switch (_stage) {
              _CaptureStage.consentOff => l10n.audioConsentOffNotice,
              _CaptureStage.micDenied => l10n.audioMicDeniedNotice,
              _ => l10n.audioMicUnavailableNotice,
            }, key: const Key('audio-unavailable-notice')),
            const SizedBox(height: 12),
            BigButton(
              key: const Key('audio-skip'),
              label: l10n.audioSkipNeutral,
              onPressed: _skip,
            ),
          ] else if (_stage == _CaptureStage.saved) ...[
            SafarNotice(l10n.audioUploadSaved, key: const Key('audio-saved')),
            if (_attachment case final attachment?) ...[
              const SizedBox(height: 8),
              SelectableText(
                ltrIsolate(attachment.storageKey),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
              OutlinedButton.icon(
                key: const Key('audio-copy-storage-key'),
                onPressed: () => _copyStorageKey(attachment.storageKey),
                icon: const Icon(Icons.copy_outlined),
                label: Text(l10n.audioCopyStorageKey),
              ),
            ],
          ] else ...[
            if (_stage == _CaptureStage.uploadFailed || _error != null) ...[
              SafarNotice(
                _error ??
                    switch (_saveStep) {
                      _SaveStep.prepare => l10n.audioPrepareFailed,
                      _SaveStep.upload => l10n.audioUploadFailed,
                      _SaveStep.attach => l10n.audioAttachFailed,
                    },
                error: true,
              ),
              const SizedBox(height: 12),
            ],
            if (_stage == _CaptureStage.ready) ...[
              BigButton(
                key: const Key('audio-record'),
                label: l10n.audioRecordStart,
                onPressed: _startRecording,
              ),
            ] else if (_stage == _CaptureStage.recording) ...[
              SafarNotice(
                l10n.audioRecordingInProgress,
                key: const Key('audio-recording-status'),
              ),
              const SizedBox(height: 12),
              BigButton(
                key: const Key('audio-stop'),
                label: l10n.audioRecordStop,
                onPressed: _stopRecording,
              ),
            ] else if (_stage == _CaptureStage.recorded ||
                _stage == _CaptureStage.uploadFailed) ...[
              if (_clip != null) ...[
                Text(
                  l10n.audioClipReady(
                    (_clip!.durationMs / 1000.0).toStringAsFixed(1),
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('audio-play'),
                    onPressed: _togglePlayback,
                    icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
                    label: Text(
                      _playing ? l10n.audioStopPlayback : l10n.audioPlayBack,
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('audio-rerecord'),
                    onPressed: _startRecording,
                    icon: const Icon(Icons.mic_none),
                    label: Text(l10n.audioRecordAgain),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              BigButton(
                key: Key(
                  _stage == _CaptureStage.uploadFailed
                      ? 'audio-retry-upload'
                      : 'audio-upload',
                ),
                label: _stage == _CaptureStage.uploadFailed
                    ? l10n.audioUploadRetry
                    : l10n.audioSaveUpload,
                onPressed: _upload,
              ),
            ] else if (_stage == _CaptureStage.uploading) ...[
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      semanticsLabel: l10n.loadingLabel,
                    ),
                    const SizedBox(height: 10),
                    Text(switch (_saveStep) {
                      _SaveStep.prepare => l10n.audioPreparingUpload,
                      _SaveStep.upload => l10n.audioUploading,
                      _SaveStep.attach => l10n.audioAttaching,
                    }),
                  ],
                ),
              ),
            ],
            if (_stage != _CaptureStage.uploading) ...[
              const SizedBox(height: 8),
              TextButton(
                key: const Key('audio-skip'),
                onPressed: _skip,
                child: Text(l10n.audioSkipNeutral),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Debug-only voice check screen reachable from Settings so developers and QA
/// can test live microphone capture, playback, MinIO upload, retry safety, and
/// consent-off neutral skip without altering Week 1.
class VoiceCheckScreen extends StatefulWidget {
  const VoiceCheckScreen({super.key, required this.child});

  final ChildSummary child;

  @override
  State<VoiceCheckScreen> createState() => _VoiceCheckScreenState();
}

class _VoiceCheckScreenState extends State<VoiceCheckScreen> {
  final String _clipKey = 'voice-check-${const Uuid().v4()}';
  String? _runId;
  bool _skipped = false;

  Future<String> _ensureTestRun() async {
    if (_runId != null) return _runId!;
    final api = ServicesScope.of(context).api;
    final sessionId = await api.startSession(widget.child.id, null);
    final runId = await api.startRun(
      sessionId: sessionId,
      activity: 'speak_this_line',
      version: '1.0.0',
      dayIndex: null,
    );
    _runId = runId;
    return runId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: l10n.debugVoiceCheckTitle,
      subtitle: Text(widget.child.name),
      onBack: Navigator.of(context).pop,
      maxWidth: 620,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_skipped)
            SafarNotice(
              l10n.debugVoiceCheckSkipped,
              key: const Key('voice-check-skipped'),
            )
          else
            AudioCapturePanel(
              childId: widget.child.id,
              clipKey: _clipKey,
              promptText: l10n.debugVoiceCheckPrompt,
              ensureActivityRunId: _ensureTestRun,
              onAttached: (_) {},
              onSkipped: () => setState(() => _skipped = true),
            ),
        ],
      ),
    );
  }
}
