import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

enum _ReviewQueueKind { safety, support }

class ApprovedReviews extends StatefulWidget {
  const ApprovedReviews({super.key, required this.queues});
  final List<String> queues;
  @override
  State<ApprovedReviews> createState() => _ApprovedReviewsState();
}

class _ApprovedReviewsState extends State<ApprovedReviews> {
  late _ReviewQueueKind _queueKind;
  String _safetyStatus = 'open';
  String _supportStatus = 'pending_review';
  List<SafetyFlagItem> _safetyFlags = const [];
  List<SupportSignalItem> _supportSignals = const [];
  bool _reviewsLoading = false;
  Object? _reviewsError;
  int _reviewsRequestId = 0;

  @override
  void initState() {
    super.initState();
    _queueKind = widget.queues.contains('safety_flags')
        ? _ReviewQueueKind.safety
        : _ReviewQueueKind.support;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadReviews();
    });
  }

  Future<void> _loadReviews() async {
    final requestId = ++_reviewsRequestId;
    if (!widget.queues.contains(
      _queueKind == _ReviewQueueKind.safety
          ? 'safety_flags'
          : 'support_signals',
    )) {
      return;
    }
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });
    try {
      final api = ServicesScope.of(context).api;
      if (_queueKind == _ReviewQueueKind.safety) {
        final rows = await api.safetyFlags(status: _safetyStatus);
        if (!mounted || requestId != _reviewsRequestId) return;
        setState(() {
          _safetyFlags = rows;
          _reviewsLoading = false;
        });
      } else {
        final rows = await api.supportSignals(status: _supportStatus);
        if (!mounted || requestId != _reviewsRequestId) return;
        setState(() {
          _supportSignals = rows;
          _reviewsLoading = false;
        });
      }
    } on Object catch (e) {
      if (!mounted || requestId != _reviewsRequestId) return;
      setState(() {
        _reviewsError = e;
        _reviewsLoading = false;
      });
    }
  }

  Future<void> _reviewFlag(SafetyFlagItem flag, String targetStatus) async {
    final api = ServicesScope.of(context).api;
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _ReviewSafetyFlagDialog(
        targetStatus: targetStatus,
        save: (note) =>
            api.reviewSafetyFlag(flag.id, status: targetStatus, note: note),
      ),
    );
    if (mounted && updated == true) {
      await _loadReviews();
    }
  }

  Future<void> _reviewSignal(
    SupportSignalItem signal,
    String targetStatus,
  ) async {
    final l10n = AppLocalizations.of(context);
    final api = ServicesScope.of(context).api;
    final actionLabel = targetStatus == 'confirmed'
        ? l10n.adminReviewConfirmSignal
        : l10n.adminReviewMarkDismissed;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.adminReviewActionTitle),
        content: Text(l10n.adminReviewSignalPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            key: const Key('confirm-signal-review'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.reviewSupportSignal(signal.id, status: targetStatus);
      if (mounted) await _loadReviews();
    } on Object catch (e) {
      if (mounted) setState(() => _reviewsError = e);
    }
  }

  String _safetyStatusLabel(AppLocalizations l10n, String status) =>
      switch (status) {
        'open' => l10n.adminStatusOpen,
        'reviewed' => l10n.adminStatusReviewed,
        'referred' => l10n.adminStatusReferred,
        _ => l10n.adminStatusDismissed,
      };

  String _supportStatusLabel(AppLocalizations l10n, String status) =>
      switch (status) {
        'pending_review' => l10n.adminStatusPending,
        'confirmed' => l10n.adminStatusConfirmed,
        _ => l10n.adminStatusDismissed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.queues.contains('safety_flags'))
              ChoiceChip(
                key: const Key('admin-queue-safety'),
                label: Text(l10n.adminQueueSafety),
                selected: _queueKind == _ReviewQueueKind.safety,
                onSelected: _reviewsLoading
                    ? null
                    : (_) {
                        setState(() => _queueKind = _ReviewQueueKind.safety);
                        _loadReviews();
                      },
              ),
            if (widget.queues.contains('support_signals'))
              ChoiceChip(
                key: const Key('admin-queue-support'),
                label: Text(l10n.adminQueueSupport),
                selected: _queueKind == _ReviewQueueKind.support,
                onSelected: _reviewsLoading
                    ? null
                    : (_) {
                        setState(() => _queueKind = _ReviewQueueKind.support);
                        _loadReviews();
                      },
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_queueKind == _ReviewQueueKind.safety)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final st in ['open', 'reviewed', 'referred', 'dismissed'])
                ChoiceChip(
                  key: ValueKey('safety-status-$st'),
                  label: Text(_safetyStatusLabel(l10n, st)),
                  selected: _safetyStatus == st,
                  onSelected: _reviewsLoading
                      ? null
                      : (_) {
                          setState(() => _safetyStatus = st);
                          _loadReviews();
                        },
                ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final st in ['pending_review', 'confirmed', 'dismissed'])
                ChoiceChip(
                  key: ValueKey('support-status-$st'),
                  label: Text(_supportStatusLabel(l10n, st)),
                  selected: _supportStatus == st,
                  onSelected: _reviewsLoading
                      ? null
                      : (_) {
                          setState(() => _supportStatus = st);
                          _loadReviews();
                        },
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (_reviewsLoading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_reviewsError != null) ...[
          SafarNotice(apiErrorMessage(l10n, _reviewsError!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _loadReviews),
        ] else if (_queueKind == _ReviewQueueKind.safety) ...[
          if (_safetyFlags.isEmpty) SafarNotice(l10n.adminNoReviewItems),
          for (final flag in _safetyFlags)
            Card(
              key: ValueKey('safety-flag-${flag.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _pill(
                          context,
                          _safetyStatusLabel(l10n, flag.status),
                          flag.status == 'open'
                              ? SafarColors.peach
                              : SafarColors.mint,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      flag.rule.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.adminChildRef(ltrIsolate(flag.childId)),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    Text(
                      dates.formatMediumDate(flag.createdAt.toLocal()),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    for (final entry in flag.reviews) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_safetyStatusLabel(l10n, entry.status)}'
                        '${entry.note == null ? '' : ' · ${entry.note!}'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (flag.status == 'open' || flag.status == 'reviewed') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (flag.status == 'open')
                            OutlinedButton(
                              key: ValueKey('flag-review-${flag.id}'),
                              onPressed: () => _reviewFlag(flag, 'reviewed'),
                              child: Text(l10n.adminReviewMarkReviewed),
                            ),
                          FilledButton(
                            key: ValueKey('flag-refer-${flag.id}'),
                            onPressed: () => _reviewFlag(flag, 'referred'),
                            child: Text(l10n.adminReviewMarkReferred),
                          ),
                          TextButton(
                            key: ValueKey('flag-dismiss-${flag.id}'),
                            onPressed: () => _reviewFlag(flag, 'dismissed'),
                            child: Text(l10n.adminReviewMarkDismissed),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadReviews,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ] else ...[
          if (_supportSignals.isEmpty) SafarNotice(l10n.adminNoReviewItems),
          for (final sig in _supportSignals)
            Card(
              key: ValueKey('support-signal-${sig.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _pill(
                          context,
                          _supportStatusLabel(l10n, sig.status),
                          sig.status == 'pending_review'
                              ? SafarColors.peach
                              : SafarColors.mint,
                        ),
                        _pill(
                          context,
                          sig.origin.replaceAll('_', ' '),
                          SafarColors.ivory,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sig.kind.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.adminChildRef(ltrIsolate(sig.childId)),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    if (sig.note != null && sig.note!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(sig.note!),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      dates.formatMediumDate(sig.createdAt.toLocal()),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    if (sig.status == 'pending_review') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            key: ValueKey('signal-confirm-${sig.id}'),
                            onPressed: () => _reviewSignal(sig, 'confirmed'),
                            child: Text(l10n.adminReviewConfirmSignal),
                          ),
                          TextButton(
                            key: ValueKey('signal-dismiss-${sig.id}'),
                            onPressed: () => _reviewSignal(sig, 'dismissed'),
                            child: Text(l10n.adminReviewMarkDismissed),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadReviews,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ],
      ],
    );
  }

  Widget _pill(BuildContext context, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: SafarColors.line),
    ),
    child: Text(label, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _ReviewSafetyFlagDialog extends StatefulWidget {
  const _ReviewSafetyFlagDialog({
    required this.targetStatus,
    required this.save,
  });

  final String targetStatus;
  final Future<SafetyFlagItem> Function(String? note) save;

  @override
  State<_ReviewSafetyFlagDialog> createState() =>
      _ReviewSafetyFlagDialogState();
}

class _ReviewSafetyFlagDialogState extends State<_ReviewSafetyFlagDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final cleaned = _note.text.trim();
    try {
      await widget.save(cleaned.isEmpty ? null : cleaned);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actionLabel = switch (widget.targetStatus) {
      'reviewed' => l10n.adminReviewMarkReviewed,
      'referred' => l10n.adminReviewMarkReferred,
      _ => l10n.adminReviewMarkDismissed,
    };
    return AlertDialog(
      title: Text(l10n.adminReviewActionTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('review-flag-note'),
            controller: _note,
            enabled: !_busy,
            maxLength: 4000,
            maxLines: 3,
            decoration: InputDecoration(hintText: l10n.adminReviewNoteHint),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          key: const Key('review-flag-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
