import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

void openGuardianHistory(BuildContext context, ChildSummary child) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          GuardianHistoryScreen(key: ValueKey(child.id), child: child),
    ),
  );
}

class GuardianHistoryScreen extends StatefulWidget {
  const GuardianHistoryScreen({super.key, required this.child});

  final ChildSummary child;

  @override
  State<GuardianHistoryScreen> createState() => _GuardianHistoryScreenState();
}

class _GuardianHistoryScreenState extends State<GuardianHistoryScreen> {
  int? _selectedDays;
  LearningHistory? _history;
  Object? _error;
  bool _loading = true;
  int _requestVersion = 0;
  String? _loadedChildId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedChildId != widget.child.id) {
      _loadedChildId = widget.child.id;
      _fetch();
    }
  }

  @override
  void didUpdateWidget(covariant GuardianHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child.id != widget.child.id) {
      _loadedChildId = widget.child.id;
      _selectedDays = null;
      _history = null;
      _error = null;
      _fetch();
    }
  }

  Future<void> _fetch() async {
    final childId = widget.child.id;
    final days = _selectedDays;
    final version = ++_requestVersion;
    setState(() {
      _loading = true;
      _error = null;
      if (_history != null && _history!.childId != childId) {
        _history = null;
      }
    });
    try {
      final result = await ServicesScope.of(context).api
          .learningHistory(childId, days: days);
      if (!mounted ||
          version != _requestVersion ||
          widget.child.id != childId) {
        return;
      }
      if (result.childId != childId) return;
      setState(() {
        _history = result;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted ||
          version != _requestVersion ||
          widget.child.id != childId) {
        return;
      }
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _selectDays(int? days) {
    if (_selectedDays == days) return;
    setState(() => _selectedDays = days);
    _fetch();
  }

  String _activityDescription(AppLocalizations l10n, String activity) =>
      switch (activity) {
        'stars_not_clouds' => l10n.historyDescStars,
        'watch_the_pond' => l10n.historyDescPond,
        'which_word' => l10n.historyDescWhichWord,
        'copy_the_pattern' => l10n.historyDescCopyPattern,
        'sensory_setup' => l10n.historyDescSensory,
        _ => l10n.historyDescDefault,
      };

  String _categoryLabel(AppLocalizations l10n, LearningHistoryItem item) =>
      switch (item.category) {
        'week1' =>
          item.dayIndex != null
              ? l10n.historyCategoryWeek1Day(item.dayIndex!)
              : l10n.historyCategoryWeek1,
        'assigned_practice' => l10n.historyCategoryAssigned,
        'recheck' => l10n.historyCategoryRecheck(item.recheckSequence ?? 1),
        _ => l10n.historyCategoryPractice,
      };

  ({String label, IconData icon, Color color}) _statusMeta(
    AppLocalizations l10n,
    String status,
  ) => switch (status) {
    'completed' => (
      label: l10n.historyStatusCompleted,
      icon: Icons.check_circle_outline,
      color: SafarColors.mint,
    ),
    'skipped' => (
      label: l10n.historyStatusSkipped,
      icon: Icons.skip_next_rounded,
      color: SafarColors.sand,
    ),
    'stopped' => (
      label: l10n.historyStatusStopped,
      icon: Icons.pause_circle_outline,
      color: SafarColors.sand,
    ),
    _ => (
      label: l10n.historyStatusAssigned,
      icon: Icons.event_note,
      color: SafarColors.peach,
    ),
  };

  String _nextPhaseText(AppLocalizations l10n, NextPracticeSummary next) =>
      switch (next.phase) {
        'recheck' => l10n.progressNextRecheck(
          next.recheckSequence ?? 1,
          next.suggestedActivities.length,
        ),
        'plan' => l10n.progressNextPlan,
        _ => l10n.progressNextWeek1(next.dayIndex ?? 1),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: l10n.historyTitle,
      subtitle: Text(widget.child.name),
      onBack: Navigator.of(context).pop,
      details: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: _loading ? null : _fetch,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.dashboardRefresh),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const Key('history-filter-all'),
                label: Text(l10n.historyFilterAll),
                selected: _selectedDays == null,
                onSelected: _loading ? null : (_) => _selectDays(null),
              ),
              ChoiceChip(
                key: const Key('history-filter-7'),
                label: Text(l10n.historyFilter7Days),
                selected: _selectedDays == 7,
                onSelected: _loading ? null : (_) => _selectDays(7),
              ),
              ChoiceChip(
                key: const Key('history-filter-30'),
                label: Text(l10n.historyFilter30Days),
                selected: _selectedDays == 30,
                onSelected: _loading ? null : (_) => _selectDays(30),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      semanticsLabel: l10n.loadingLabel,
                    ),
                    const SizedBox(height: 12),
                    Text(l10n.historyLoading, textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          else if (_error != null) ...[
            SafarNotice(
              _error is ApiException &&
                      const {
                        403,
                        404,
                      }.contains((_error as ApiException).statusCode)
                  ? l10n.dashboardAccessChanged
                  : apiErrorMessage(l10n, _error!),
              key: const Key('history-error'),
              error: true,
            ),
            const SizedBox(height: 12),
            BigButton(
              key: const Key('history-retry'),
              label: l10n.tryAgain,
              onPressed: _fetch,
            ),
          ] else if (_history != null) ...[
            _summaryPanel(context, l10n, _history!),
            const SizedBox(height: 16),
            if (_history!.sharedNotes.isNotEmpty) ...[
              _sharedNotesSection(context, l10n, _history!.sharedNotes),
              const SizedBox(height: 16),
            ],
            if (_history!.items.isEmpty)
              SafarNotice(
                _selectedDays == null
                    ? l10n.historyEmptyAll
                    : l10n.historyEmptyRange,
                key: const Key('history-empty'),
              )
            else
              for (final item in _history!.items)
                _timelineCard(context, l10n, item),
          ],
        ],
      ),
    );
  }

  Widget _sharedNotesSection(
    BuildContext context,
    AppLocalizations l10n,
    List<SharedPracticeNote> notes,
  ) {
    final dates = MaterialLocalizations.of(context);
    return Column(
      key: const Key('guardian-shared-notes-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.guardianSharedNotesHeading,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SafarPanel(
              key: ValueKey('guardian-shared-note-${note.id}'),
              color: SafarColors.lavender,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (note.activity != null) ...[
                    Text(
                      activityLabel(l10n, note.activity!),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    l10n.therapistNoteWhatHelpedLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(note.whatHelped),
                  const SizedBox(height: 6),
                  Text(
                    l10n.therapistNoteTryNextLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(note.tryNext),
                  const SizedBox(height: 6),
                  Text(
                    l10n.guardianSharedNoteBy(
                      note.authorName ?? l10n.dashboardTherapist,
                      dates.formatMediumDate(note.sharedAt.toLocal()),
                    ),
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: SafarColors.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _summaryPanel(
    BuildContext context,
    AppLocalizations l10n,
    LearningHistory history,
  ) {
    final next = history.nextPractice;
    final baseline = history.baselineSummary;
    final pendingLabels = [
      for (final key in next.pendingAssignments) activityLabel(l10n, key),
    ];
    final moduleLabels = [
      for (final key in next.planModules) moduleLabel(l10n, key),
    ];

    return SafarPanel(
      key: const Key('history-summary-panel'),
      color: SafarColors.mint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.historyNextHeading,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.progressDaysSummary(
              history.week1CompletedDays.length,
              history.week1TotalDays,
            ),
            key: const Key('history-days-summary'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (history.week1CompletedDays.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              l10n.historyCompletedDaysList(
                history.week1CompletedDays.join(', '),
              ),
              key: const Key('history-days-list'),
            ),
          ],
          const SizedBox(height: 8),
          Text(_nextPhaseText(l10n, next)),
          if (pendingLabels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(l10n.historyNextAssigned(pendingLabels.join(', '))),
          ],
          if (moduleLabels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(l10n.historyNextPlanFocus(moduleLabels.join(', '))),
          ],
          if (baseline.hasBaseline) ...[
            const SizedBox(height: 8),
            Text(
              baseline.steadyOrGrowingCount != null &&
                      baseline.dimensionsTracked > 0
                  ? l10n.historyBaselineRecheckNote(
                      baseline.steadyOrGrowingCount!,
                      baseline.dimensionsTracked,
                    )
                  : l10n.historyBaselineRecorded,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: SafarColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _timelineCard(
    BuildContext context,
    AppLocalizations l10n,
    LearningHistoryItem item,
  ) {
    final dates = MaterialLocalizations.of(context);
    final status = _statusMeta(l10n, item.status);
    final dateText = dates.formatMediumDate(item.occurredAt.toLocal());
    final dueText = item.dueDate == null
        ? null
        : '${l10n.dashboardDueDate}: ${dates.formatMediumDate(item.dueDate!)}';

    return Card(
      key: ValueKey('history-item-${item.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _tag(
                  context,
                  label: status.label,
                  color: status.color,
                  icon: status.icon,
                ),
                _tag(
                  context,
                  label: _categoryLabel(l10n, item),
                  color: SafarColors.ivory,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              activityLabel(l10n, item.activity),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(_activityDescription(l10n, item.activity)),
            const SizedBox(height: 8),
            Text(
              dueText == null ? dateText : '$dateText · $dueText',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: SafarColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(
    BuildContext context, {
    required String label,
    required Color color,
    IconData? icon,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: SafarColors.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 4)],
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
      ],
    ),
  );
}
