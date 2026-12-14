import 'dart:async';

import 'package:flutter/material.dart';

import '../api/dashboard_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

const _publishedActivities = [
  'stars_not_clouds',
  'watch_the_pond',
  'which_word',
  'copy_the_pattern',
];

class TherapistGoalsTab extends StatefulWidget {
  const TherapistGoalsTab({super.key, required this.childId});

  final String childId;

  @override
  State<TherapistGoalsTab> createState() => _TherapistGoalsTabState();
}

class _TherapistGoalsTabState extends State<TherapistGoalsTab> {
  String get _filterPreference => 'therapist-goals-filter.${widget.childId}';
  String? _statusFilter;
  List<PracticeGoalItem> _goals = const [];
  bool _loading = true;
  Object? _error;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_restoreFilter());
    }
  }

  Future<void> _restoreFilter() async {
    final saved = await ServicesScope.of(context).dashboardPreferences
        .readChoice(_filterPreference, const {'open', 'reviewed'});
    if (!mounted) return;
    _statusFilter = saved;
    await _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ServicesScope.of(context).api
          .practiceGoals(widget.childId, status: _statusFilter);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _goals = rows;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _addGoal() async {
    final api = ServicesScope.of(context).api;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _AddGoalDialog(
        save: (title, activity, followUp, note) => api.createPracticeGoal(
          widget.childId,
          title: title,
          suggestedActivity: activity,
          followUpDate: followUp,
          note: note,
        ),
      ),
    );
    if (mounted && created == true) {
      await _load();
    }
  }

  Future<void> _toggleStatus(PracticeGoalItem item, String targetStatus) async {
    final api = ServicesScope.of(context).api;
    try {
      await api.updatePracticeGoal(
        widget.childId,
        item.id,
        status: targetStatus,
      );
      if (mounted) await _load();
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  String _goalActionLabel(AppLocalizations l10n, String action) =>
      switch (action) {
        'created' => l10n.therapistGoalActionCreated,
        'reviewed' => l10n.therapistGoalActionReviewed,
        'reopened' => l10n.therapistGoalActionReopened,
        _ => l10n.therapistGoalActionUpdated,
      };

  void _showHistory(BuildContext context, PracticeGoalItem item) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.therapistGoalHistoryTitle),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final ev in item.history) ...[
              Text(
                _goalActionLabel(l10n, ev.action),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${dates.formatMediumDate(ev.createdAt.toLocal())}'
                '${ev.actorName == null ? '' : ' · ${ev.actorName!}'}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
              if (ev.note != null) Text(ev.note!),
              const SizedBox(height: 10),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: Navigator.of(dialog).pop,
            child: Text(l10n.dashboardCancel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final filters = <(String?, String)>[
      (null, l10n.adminFilterAll),
      ('open', l10n.adminStatusOpen),
      ('reviewed', l10n.adminStatusReviewed),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigButton(
          key: const Key('therapist-add-goal'),
          label: l10n.therapistAddGoal,
          onPressed: _addGoal,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in filters)
              ChoiceChip(
                key: ValueKey('goals-filter-${key ?? 'all'}'),
                label: Text(label),
                selected: _statusFilter == key,
                onSelected: _loading
                    ? null
                    : (_) {
                        setState(() => _statusFilter = key);
                        unawaited(
                          ServicesScope.of(context).dashboardPreferences
                              .write(_filterPreference, key),
                        );
                        _load();
                      },
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_error != null) ...[
          SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _load),
        ] else ...[
          if (_goals.isEmpty)
            SafarNotice(
              l10n.therapistGoalNoItems,
              key: const Key('goals-empty'),
            ),
          for (final item in _goals) _goalCard(context, l10n, dates, item),
        ],
      ],
    );
  }

  Widget _goalCard(
    BuildContext context,
    AppLocalizations l10n,
    MaterialLocalizations dates,
    PracticeGoalItem item,
  ) {
    final reviewed = item.status == 'reviewed';
    return Card(
      key: ValueKey('practice-goal-${item.id}'),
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
                _chipBadge(
                  context,
                  reviewed ? l10n.adminStatusReviewed : l10n.adminStatusOpen,
                  reviewed ? SafarColors.mint : SafarColors.lavender,
                ),
                if (item.isFollowUpDue)
                  _chipBadge(context, l10n.therapistGoalDue, SafarColors.peach),
                if (item.suggestedActivity != null)
                  _chipBadge(
                    context,
                    activityLabel(l10n, item.suggestedActivity!),
                    SafarColors.ivory,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(item.title, style: Theme.of(context).textTheme.titleMedium),
            if (item.followUpDate != null) ...[
              const SizedBox(height: 4),
              Text(
                l10n.therapistGoalFollowUpLabel(
                  dates.formatMediumDate(item.followUpDate!),
                ),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (item.updatedByName != null) ...[
              const SizedBox(height: 4),
              Text(
                '${l10n.therapistGoalUpdatedBy(item.updatedByName!)} · '
                '${dates.formatMediumDate(item.updatedAt.toLocal())}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  key: ValueKey('goal-history-${item.id}'),
                  onPressed: () => _showHistory(context, item),
                  child: Text(l10n.therapistGoalHistoryButton),
                ),
                if (!reviewed)
                  OutlinedButton(
                    key: ValueKey('goal-review-${item.id}'),
                    onPressed: () => _toggleStatus(item, 'reviewed'),
                    child: Text(l10n.therapistGoalMarkReviewed),
                  )
                else
                  OutlinedButton(
                    key: ValueKey('goal-reopen-${item.id}'),
                    onPressed: () => _toggleStatus(item, 'open'),
                    child: Text(l10n.therapistGoalReopen),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddGoalDialog extends StatefulWidget {
  const _AddGoalDialog({required this.save});

  final Future<PracticeGoalItem> Function(
    String title,
    String? activity,
    DateTime? followUpDate,
    String? note,
  )
  save;

  @override
  State<_AddGoalDialog> createState() => _AddGoalDialogState();
}

class _AddGoalDialogState extends State<_AddGoalDialog> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  String? _activity;
  DateTime? _followUp;
  bool _busy = false;
  bool _blank = false;
  Object? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final l10n = AppLocalizations.of(context);
    final now = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _followUp ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      cancelText: l10n.dashboardCancel,
    );
    if (mounted && selected != null) {
      setState(() => _followUp = selected);
    }
  }

  Future<void> _submit() async {
    final cleanedTitle = _title.text.trim();
    if (cleanedTitle.isEmpty) {
      setState(() => _blank = true);
      return;
    }
    setState(() {
      _busy = true;
      _blank = false;
      _error = null;
    });
    final cleanedNote = _note.text.trim();
    try {
      await widget.save(
        cleanedTitle,
        _activity,
        _followUp,
        cleanedNote.isEmpty ? null : cleanedNote,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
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
    final dates = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.therapistAddGoal),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('goal-title-field'),
            controller: _title,
            enabled: !_busy,
            maxLength: 200,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: l10n.therapistGoalTitleHint,
              errorText: _blank ? l10n.therapistGoalTitleRequired : null,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: const Key('goal-activity-field'),
            initialValue: _activity,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.therapistGoalSuggestedGame,
            ),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.therapistGoalNoGame),
              ),
              for (final act in _publishedActivities)
                DropdownMenuItem<String?>(
                  value: act,
                  child: Text(activityLabel(l10n, act)),
                ),
            ],
            onChanged: _busy ? null : (v) => setState(() => _activity = v),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('goal-date-pick'),
            onPressed: _busy ? null : _pickDate,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(
              _followUp == null
                  ? l10n.therapistGoalFollowUpOptional
                  : dates.formatMediumDate(_followUp!),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('goal-note-field'),
            controller: _note,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(hintText: l10n.therapistGoalNoteHint),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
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
          key: const Key('goal-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.dashboardSave),
        ),
      ],
    );
  }
}

class TherapistNotesTab extends StatefulWidget {
  const TherapistNotesTab({super.key, required this.childId});

  final String childId;

  @override
  State<TherapistNotesTab> createState() => _TherapistNotesTabState();
}

class _TherapistNotesTabState extends State<TherapistNotesTab> {
  String get _filterPreference => 'therapist-notes-filter.${widget.childId}';
  String? _statusFilter;
  List<PracticeNoteItem> _notes = const [];
  bool _loading = true;
  Object? _error;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_restoreFilter());
    }
  }

  Future<void> _restoreFilter() async {
    final saved = await ServicesScope.of(context).dashboardPreferences
        .readChoice(_filterPreference, const {'draft', 'shared'});
    if (!mounted) return;
    _statusFilter = saved;
    await _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ServicesScope.of(context).api
          .practiceNotes(widget.childId, status: _statusFilter);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _notes = rows;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _openEditor({PracticeNoteItem? existing}) async {
    final api = ServicesScope.of(context).api;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        existing: existing,
        save: (activity, whatHelped, tryNext) => existing == null
            ? api.createPracticeNote(
                widget.childId,
                activity: activity,
                whatHelped: whatHelped,
                tryNext: tryNext,
              )
            : api.updatePracticeNoteDraft(
                widget.childId,
                existing.id,
                activity: activity,
                whatHelped: whatHelped,
                tryNext: tryNext,
              ),
      ),
    );
    if (mounted && saved == true) {
      await _load();
    }
  }

  Future<void> _previewAndShare(PracticeNoteItem item) async {
    final api = ServicesScope.of(context).api;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.therapistNotePreviewTitle),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.therapistNotePreviewIntro),
            const SizedBox(height: 12),
            SafarPanel(
              color: SafarColors.lavender,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (item.activity != null) ...[
                    Text(
                      activityLabel(l10n, item.activity!),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    l10n.therapistNoteWhatHelpedLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(item.whatHelped),
                  const SizedBox(height: 8),
                  Text(
                    l10n.therapistNoteTryNextLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(item.tryNext),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            key: const Key('note-confirm-share'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.therapistNoteConfirmShare),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.sharePracticeNote(widget.childId, item.id);
      if (mounted) await _load();
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final filters = <(String?, String)>[
      (null, l10n.adminFilterAll),
      ('draft', l10n.therapistNoteFilterDrafts),
      ('shared', l10n.therapistNoteFilterShared),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigButton(
          key: const Key('therapist-new-note'),
          label: l10n.therapistNewNote,
          onPressed: () => _openEditor(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in filters)
              ChoiceChip(
                key: ValueKey('notes-filter-${key ?? 'all'}'),
                label: Text(label),
                selected: _statusFilter == key,
                onSelected: _loading
                    ? null
                    : (_) {
                        setState(() => _statusFilter = key);
                        unawaited(
                          ServicesScope.of(context).dashboardPreferences
                              .write(_filterPreference, key),
                        );
                        _load();
                      },
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_error != null) ...[
          SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _load),
        ] else ...[
          if (_notes.isEmpty)
            SafarNotice(
              l10n.therapistNoteNoItems,
              key: const Key('notes-empty'),
            ),
          for (final item in _notes) _noteCard(context, l10n, dates, item),
        ],
      ],
    );
  }

  Widget _noteCard(
    BuildContext context,
    AppLocalizations l10n,
    MaterialLocalizations dates,
    PracticeNoteItem item,
  ) {
    final shared = item.status == 'shared';
    return Card(
      key: ValueKey('practice-note-${item.id}'),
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
                _chipBadge(
                  context,
                  shared
                      ? l10n.therapistNoteStatusShared
                      : l10n.therapistNoteStatusDraft,
                  shared ? SafarColors.mint : SafarColors.peach,
                ),
                if (item.activity != null)
                  _chipBadge(
                    context,
                    activityLabel(l10n, item.activity!),
                    SafarColors.ivory,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.therapistNoteWhatHelpedLabel,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(item.whatHelped),
            const SizedBox(height: 6),
            Text(
              l10n.therapistNoteTryNextLabel,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(item.tryNext),
            if (item.sharedAt != null) ...[
              const SizedBox(height: 6),
              Text(
                l10n.guardianSharedNoteBy(
                  item.sharedByName ?? item.authorName ?? '',
                  dates.formatMediumDate(item.sharedAt!.toLocal()),
                ),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (!shared) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    key: ValueKey('note-edit-${item.id}'),
                    onPressed: () => _openEditor(existing: item),
                    child: Text(l10n.therapistEditDraft),
                  ),
                  FilledButton(
                    key: ValueKey('note-preview-share-${item.id}'),
                    onPressed: () => _previewAndShare(item),
                    child: Text(l10n.therapistNotePreviewShare),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({required this.save, this.existing});

  final PracticeNoteItem? existing;
  final Future<PracticeNoteItem> Function(
    String? activity,
    String whatHelped,
    String tryNext,
  )
  save;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  String? _activity;
  late final TextEditingController _helped;
  late final TextEditingController _next;
  bool _busy = false;
  bool _missing = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _activity = widget.existing?.activity;
    _helped = TextEditingController(text: widget.existing?.whatHelped ?? '');
    _next = TextEditingController(text: widget.existing?.tryNext ?? '');
  }

  @override
  void dispose() {
    _helped.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final helped = _helped.text.trim();
    final next = _next.text.trim();
    if (helped.isEmpty || next.isEmpty) {
      setState(() => _missing = true);
      return;
    }
    setState(() {
      _busy = true;
      _missing = false;
      _error = null;
    });
    try {
      await widget.save(_activity, helped, next);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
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
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? l10n.therapistNewNote
            : l10n.therapistEditDraft,
      ),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            key: const Key('note-activity-field'),
            initialValue: _activity,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.therapistNoteActivityOptional,
            ),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.therapistGoalNoGame),
              ),
              for (final act in _publishedActivities)
                DropdownMenuItem<String?>(
                  value: act,
                  child: Text(activityLabel(l10n, act)),
                ),
            ],
            onChanged: _busy ? null : (v) => setState(() => _activity = v),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('note-helped-field'),
            controller: _helped,
            enabled: !_busy,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: l10n.therapistNoteWhatHelpedLabel,
              hintText: l10n.therapistNoteWhatHelpedHint,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('note-next-field'),
            controller: _next,
            enabled: !_busy,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: l10n.therapistNoteTryNextLabel,
              hintText: l10n.therapistNoteTryNextHint,
            ),
          ),
          if (_missing) ...[
            const SizedBox(height: 8),
            SafarNotice(l10n.therapistNoteFieldsRequired, error: true),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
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
          key: const Key('note-save-draft'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.dashboardSave),
        ),
      ],
    );
  }
}

Widget _chipBadge(BuildContext context, String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: SafarColors.line),
  ),
  child: Text(label, style: Theme.of(context).textTheme.labelLarge),
);
