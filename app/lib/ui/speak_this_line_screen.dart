import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/dashboard_models.dart';
import '../events/event_queue.dart';
import '../events/queued_event.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'audio_capture_panel.dart';
import 'color_blocks_page.dart';
import 'common.dart';

const speakThisLine = 'speak_this_line';

class SpeakThisLineScreen extends StatefulWidget {
  const SpeakThisLineScreen({
    super.key,
    required this.childId,
    this.sessionId,
    this.runId,
    this.queue,
  });

  final String childId;
  final String? sessionId;
  final String? runId;
  final EventQueue? queue;

  @override
  State<SpeakThisLineScreen> createState() => _SpeakThisLineScreenState();
}

class _SpeakThisLineScreenState extends State<SpeakThisLineScreen> {
  final _previewSessionKey = const Uuid().v4();
  final _previewRunKey = const Uuid().v4();
  String? _previewSession;
  String? _previewRun;
  MediaAttachment? _attachment;
  SpeechTranscript? _transcript;
  Object? _finishError;
  bool _checking = false;
  bool _finishing = false;
  bool _skipped = false;

  bool get _preview => widget.runId == null;

  Future<String> _ensurePreviewRun() async {
    final api = ServicesScope.of(context).api;
    _previewSession ??=
        (await api.postJson('/sessions', {
              'child_id': widget.childId,
            }, idempotencyKey: _previewSessionKey))['id']
            as String;
    _previewRun ??=
        (await api.postJson('/activity-runs', {
              'session_id': _previewSession,
              'activity': speakThisLine,
              'activity_version': activityVersions[speakThisLine],
            }, idempotencyKey: _previewRunKey))['id']
            as String;
    return _previewRun!;
  }

  void _attached(MediaAttachment attachment) {
    setState(() => _attachment = attachment);
    if (_preview) unawaited(_checkTranscript());
  }

  void _skip() {
    if (_preview) {
      setState(() => _skipped = true);
    } else {
      unawaited(_finish());
    }
  }

  Future<void> _checkTranscript() async {
    final attachment = _attachment;
    if (attachment == null || _checking) return;
    final api = ServicesScope.of(context).api;
    setState(() => _checking = true);
    try {
      final result = await api.speechTranscript(
        widget.childId,
        attachment.mediaObjectId,
      );
      if (mounted) setState(() => _transcript = result);
    } on Exception {
      if (mounted)
        setState(
          () => _transcript = const SpeechTranscript('unavailable', null),
        );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _finishError = null;
    });
    final status = _attachment == null ? 'skipped' : 'completed';
    try {
      final api = ServicesScope.of(context).api;
      if (_preview) {
        if (_previewRun case final run?) await api.endRun(run, status);
        if (_previewSession case final session?)
          await api.endSession(session, null);
      } else if (status == 'skipped') {
        await widget.queue!.enqueue(
          QueuedEvent.create(
            childId: widget.childId,
            sessionId: widget.sessionId!,
            activityRunId: widget.runId!,
            activity: speakThisLine,
            eventType: 'skip',
            eventId: const Uuid().v5(widget.runId!, 'speak_this_line:skip'),
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(_preview ? null : status);
    } on Exception catch (error) {
      if (mounted) setState(() => _finishError = error);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final promptLocale = locale.languageCode == 'ur'
        ? (locale.scriptCode == 'Latn' ? 'ur-Latn' : 'ur')
        : 'en';
    final transcript = _transcript;
    return ColorBlocksPage(
      title: l10n.activitySpeak,
      subtitle: Text(l10n.speakTextInstruction),
      onBack: _finish,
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
              childId: widget.childId,
              clipKey: 'speak-this-line',
              promptText: l10n.speakTextPrompt,
              promptLocale: promptLocale,
              showStorageKey: kDebugMode && _preview,
              activityRunId: widget.runId,
              ensureActivityRunId: _preview ? _ensurePreviewRun : null,
              onAttached: _attached,
              onSkipped: _skip,
            ),
          if (_preview && _attachment != null) ...[
            const SizedBox(height: 12),
            SafarNotice(
              transcript?.text ??
                  (transcript?.status == 'unavailable'
                      ? l10n.speechTranscriptUnavailable
                      : l10n.speechTranscriptPending),
              key: const Key('speech-transcript'),
            ),
            TextButton(
              key: const Key('speech-check-transcript'),
              onPressed: _checking ? null : _checkTranscript,
              child: Text(l10n.speechCheckTranscript),
            ),
          ],
          if (_finishError case final error?)
            SafarNotice(apiErrorMessage(l10n, error), error: true),
          if (_attachment != null || _skipped || _finishError != null)
            BigButton(
              key: const Key('speech-done'),
              label: l10n.todayDone,
              onPressed: _finishing ? null : _finish,
            ),
        ],
      ),
    );
  }
}
