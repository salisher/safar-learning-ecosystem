import 'dart:async';

import 'package:flutter/material.dart';

import '../api/dashboard_models.dart';
import '../audio/audio_capture_service.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'dashboard_widgets.dart';

class SpeechReviewsTab extends StatefulWidget {
  const SpeechReviewsTab({super.key, required this.childId});

  final String childId;

  @override
  State<SpeechReviewsTab> createState() => _SpeechReviewsTabState();
}

class _SpeechReviewsTabState extends State<SpeechReviewsTab> {
  final _player = createPlatformAudioCapture();
  Future<List<SpeechReview>>? _reviews;
  String? _playing;
  String? _saving;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reviews ??= ServicesScope.of(context).api.speechReviews(widget.childId);
  }

  @override
  void dispose() {
    unawaited(_player.stopPlayback());
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _error = null;
      _reviews = ServicesScope.of(context).api.speechReviews(widget.childId);
    });
  }

  Future<void> _listen(SpeechReview review) async {
    final api = ServicesScope.of(context).api;
    setState(() {
      _playing = review.mediaId;
      _error = null;
    });
    try {
      final bytes = await api.speechAudio(widget.childId, review.mediaId);
      if (mounted)
        await _player.playClip(RecordedAudioClip(bytes: bytes, durationMs: 0));
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _playing = null);
    }
  }

  Future<void> _rate(SpeechReview review, String rating) async {
    setState(() => _saving = review.mediaId);
    try {
      await ServicesScope.of(context).api
          .rateSpeech(widget.childId, review.mediaId, rating);
      if (mounted) _refresh();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ratings = {
      'whole_line': l10n.speechRatingWhole,
      'part_of_line': l10n.speechRatingPart,
      'unable_to_rate': l10n.speechRatingUnable,
    };
    return DashboardLoad(
      future: _reviews,
      onRetry: _refresh,
      content: (reviews) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error case final error?)
            SafarNotice(apiErrorMessage(l10n, error), error: true),
          if (reviews.isEmpty) SafarNotice(l10n.speechReviewsEmpty),
          for (final review in reviews)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.prompt,
                      textDirection: review.promptLocale == 'ur'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                    Text(
                      review.dayIndex == null
                          ? l10n.speechPracticeClip
                          : l10n.week1Day(review.dayIndex!),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _playing == null
                              ? () => _listen(review)
                              : null,
                          child: Text(l10n.audioPlayBack),
                        ),
                        if (_playing == review.mediaId)
                          TextButton(
                            onPressed: _player.stopPlayback,
                            child: Text(l10n.audioStopPlayback),
                          ),
                        if (review.rating case final rating?)
                          Chip(
                            label: Text(
                              ratings[rating] ?? l10n.speechRatingUnable,
                            ),
                          )
                        else
                          PopupMenuButton<String>(
                            enabled: _saving == null,
                            onSelected: (rating) => _rate(review, rating),
                            itemBuilder: (_) => [
                              for (final opt in ratings.entries)
                                PopupMenuItem(
                                  value: opt.key,
                                  child: Text(opt.value),
                                ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(l10n.speechRate),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
