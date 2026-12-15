import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

mixin _DateFilters<T extends StatefulWidget> on State<T> {
  DateTime? _dateFrom;
  DateTime? _dateTo;
  Future<void> _load();
  Future<void> _pickDate({required bool isFrom}) async {
    final l10n = AppLocalizations.of(context);
    final now = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _dateFrom : _dateTo) ?? now,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 2),
      cancelText: l10n.dashboardCancel,
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (isFrom) {
        _dateFrom = selected;
        if (_dateTo != null && _dateTo!.isBefore(selected)) {
          _dateTo = selected;
        }
      } else {
        _dateTo = selected;
        if (_dateFrom != null && _dateFrom!.isAfter(selected)) {
          _dateFrom = selected;
        }
      }
    });
    await _load();
  }
}

class TeacherCalendarScreen extends StatefulWidget {
  const TeacherCalendarScreen({super.key});

  @override
  State<TeacherCalendarScreen> createState() => _TeacherCalendarScreenState();
}

class _TeacherCalendarScreenState extends State<TeacherCalendarScreen>
    with _DateFilters {
  static const _bucketPreference = 'teacher-calendar-bucket';
  String _bucket = 'all';
  List<TeacherClassSummary>? _classes;
  String? _classId;
  List<TeacherAssignmentItem> _items = const [];
  bool _loading = true;
  Object? _error;
  String? _actionBanner;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_restoreBucket());
    }
  }

  Future<void> _restoreBucket() async {
    final saved = await ServicesScope.of(context).dashboardPreferences
        .readChoice(_bucketPreference, const {
          'all',
          'upcoming',
          'past_due',
          'completed',
          'cancelled',
        });
    if (!mounted) return;
    _bucket = saved ?? 'all';
    await _load();
  }

  @override
  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ServicesScope.of(context).api;
      _classes ??= await api.teacherClasses();
      if (!mounted || requestId != _requestId) return;
      final rows = await api.teacherAssignments(
        bucket: _bucket,
        classId: _classId,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _items = rows;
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

  Future<void> _reschedule(TeacherAssignmentItem item) async {
    final api = ServicesScope.of(context).api;
    final outcome = await showDialog<({bool updated, String? apiReason})>(
      context: context,
      builder: (_) => _RescheduleDialog(
        initialDueDate: item.dueDate,
        save: (dueDate, note) => api.rescheduleTeacherAssignment(
          item.id,
          dueDate: dueDate,
          reason: note,
        ),
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome.apiReason != null) {
      setState(() => _actionBanner = outcome.apiReason);
      await _load();
    } else if (outcome.updated) {
      setState(() => _actionBanner = null);
      await _load();
    }
  }

  Future<void> _cancel(TeacherAssignmentItem item) async {
    final api = ServicesScope.of(context).api;
    final outcome = await showDialog<({bool cancelled, String? apiReason})>(
      context: context,
      builder: (_) => _CancelAssignmentDialog(
        confirm: (note) => api.cancelTeacherAssignment(item.id, reason: note),
      ),
    );
    if (!mounted || outcome == null) return;
    if (outcome.apiReason != null) {
      setState(() => _actionBanner = outcome.apiReason);
      await _load();
    } else if (outcome.cancelled) {
      setState(() => _actionBanner = null);
      await _load();
    }
  }

  ({String label, Color color}) _statusMeta(
    AppLocalizations l10n,
    TeacherAssignmentItem item,
  ) {
    if (item.status == 'cancelled') {
      return (label: l10n.teacherBucketCancelled, color: SafarColors.sand);
    }
    if (item.status == 'completed') {
      return (label: l10n.teacherBucketCompleted, color: SafarColors.mint);
    }
    if (item.isPastDue) {
      return (label: l10n.teacherBucketPastDue, color: SafarColors.peach);
    }
    return (label: l10n.teacherBucketUpcoming, color: SafarColors.lavender);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final buckets = <(String, String)>[
      ('all', l10n.adminFilterAll),
      ('upcoming', l10n.teacherBucketUpcoming),
      ('past_due', l10n.teacherBucketPastDue),
      ('completed', l10n.teacherBucketCompleted),
      ('cancelled', l10n.teacherBucketCancelled),
    ];

    return ColorBlocksPage(
      title: l10n.teacherCalendarTitle,
      onBack: Navigator.of(context).pop,
      maxWidth: 680,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (key, label) in buckets)
                ChoiceChip(
                  key: ValueKey('calendar-bucket-$key'),
                  label: Text(label),
                  selected: _bucket == key,
                  onSelected: _loading
                      ? null
                      : (_) {
                          setState(() {
                            _bucket = key;
                            _actionBanner = null;
                          });
                          unawaited(
                            ServicesScope.of(context).dashboardPreferences
                                .write(_bucketPreference, key),
                          );
                          _load();
                        },
                ),
            ],
          ),
          const SizedBox(height: 12),
          ExpansionTile(
            key: const Key('calendar-filters'),
            title: Text(l10n.auditApply),
            children: [
              DropdownButtonFormField<String?>(
                key: const Key('calendar-class-filter'),
                initialValue: _classId,
                itemHeight: null,
                isExpanded: true,
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.teacherCoverageAllClasses),
                  ),
                  for (final cls in _classes ?? const <TeacherClassSummary>[])
                    DropdownMenuItem<String?>(
                      value: cls.id,
                      child: Text(cls.name),
                    ),
                ],
                onChanged: _loading
                    ? null
                    : (value) {
                        setState(() => _classId = value);
                        _load();
                      },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('calendar-date-from'),
                    onPressed: _loading ? null : () => _pickDate(isFrom: true),
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _dateFrom == null
                          ? l10n.auditFilterFromDate
                          : dates.formatMediumDate(_dateFrom!),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('calendar-date-to'),
                    onPressed: _loading ? null : () => _pickDate(isFrom: false),
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _dateTo == null
                          ? l10n.auditFilterToDate
                          : dates.formatMediumDate(_dateTo!),
                    ),
                  ),
                  if (_classId != null || _dateFrom != null || _dateTo != null)
                    TextButton(
                      key: const Key('calendar-clear-filters'),
                      onPressed: _loading
                          ? null
                          : () {
                              setState(() {
                                _classId = null;

                                _dateFrom = null;
                                _dateTo = null;
                              });
                              _load();
                            },
                      child: Text(l10n.auditClearFilters),
                    ),
                ],
              ),
            ],
          ),
          if (_actionBanner != null) ...[
            SafarNotice(
              _actionBanner!,
              error: true,
              key: const Key('calendar-action-error'),
            ),
            const SizedBox(height: 12),
          ],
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
            if (_items.isEmpty)
              SafarNotice(
                l10n.teacherNoAssignmentsInBucket,
                key: const Key('calendar-empty'),
              ),
            for (final item in _items)
              _assignmentCard(context, l10n, dates, item),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.dashboardRefresh),
            ),
          ],
        ],
      ),
    );
  }

  Widget _assignmentCard(
    BuildContext context,
    AppLocalizations l10n,
    MaterialLocalizations dates,
    TeacherAssignmentItem item,
  ) {
    final badge = _statusMeta(l10n, item);
    return Card(
      key: ValueKey('calendar-assignment-${item.id}'),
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
                _tag(context, badge.label, badge.color),
                if (item.className != null)
                  _tag(context, item.className!, SafarColors.ivory),
                if (item.history.isNotEmpty)
                  _tag(
                    context,
                    l10n.teacherAssignmentHistoryCount(item.history.length),
                    SafarColors.sand,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              activityLabel(l10n, item.activity),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(item.childName, style: Theme.of(context).textTheme.titleSmall),
            if (item.dueDate != null) ...[
              const SizedBox(height: 4),
              Text(
                '${l10n.dashboardDueDate}: ${dates.formatMediumDate(item.dueDate!)}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (item.history.isNotEmpty)
              ExpansionTile(
                key: Key('history-${item.id}'),
                title: Text(l10n.dashboardReason),
                children: [
                  for (final event in item.history)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        event.action == 'cancelled'
                            ? l10n.teacherBucketCancelled
                            : l10n.teacherRescheduleButton,
                      ),
                      subtitle: Text(
                        [
                          dates.formatMediumDate(event.createdAt.toLocal()),
                          if (event.previousDueDate != null)
                            dates.formatMediumDate(event.previousDueDate!),
                          if (event.newDueDate != null)
                            dates.formatMediumDate(event.newDueDate!),
                          if (event.reason != null) event.reason!,
                        ].join(' · '),
                      ),
                    ),
                ],
              ),
            if (item.unavailableReason != null) ...[
              const SizedBox(height: 6),
              Text(
                item.status == 'cancelled'
                    ? l10n.calendarCancelled
                    : l10n.calendarCompleted,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (item.canModify) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: ValueKey('calendar-reschedule-${item.id}'),
                    onPressed: () => _reschedule(item),
                    child: Text(l10n.teacherRescheduleButton),
                  ),
                  TextButton(
                    key: ValueKey('calendar-cancel-${item.id}'),
                    onPressed: () => _cancel(item),
                    child: Text(l10n.teacherCancelAssignmentButton),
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

class _RescheduleDialog extends StatefulWidget {
  const _RescheduleDialog({required this.initialDueDate, required this.save});

  final DateTime? initialDueDate;
  final Future<TeacherAssignmentItem> Function(DateTime? dueDate, String? note)
  save;

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  DateTime? _dueDate;
  final _note = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _dueDate = widget.initialDueDate;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final l10n = AppLocalizations.of(context);
    final now = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 3)),
      firstDate: DateTime(
        (_dueDate?.year ?? now.year) < now.year ? _dueDate!.year : now.year - 1,
      ),
      lastDate: DateTime(
        (_dueDate?.year ?? now.year) > now.year
            ? _dueDate!.year + 1
            : now.year + 2,
      ),
      cancelText: l10n.dashboardCancel,
    );
    if (mounted && selected != null) {
      setState(() => _dueDate = selected);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final cleanedNote = _note.text.trim();
    try {
      await widget.save(_dueDate, cleanedNote.isEmpty ? null : cleanedNote);
      if (mounted) {
        Navigator.of(context).pop((updated: true, apiReason: null));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 || e.statusCode == 409) {
        Navigator.of(context).pop((
          updated: false,
          apiReason: e.statusCode == 403
              ? AppLocalizations.of(context).calendarRevoked
              : AppLocalizations.of(context).dashboardAccessChanged,
        ));
      } else {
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
      title: Text(l10n.teacherRescheduleTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            key: const Key('reschedule-pick-date'),
            onPressed: _busy ? null : _pickDate,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(
              _dueDate == null
                  ? l10n.dashboardDueOptional
                  : dates.formatMediumDate(_dueDate!),
            ),
          ),
          if (_dueDate != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const Key('reschedule-clear-date'),
                onPressed: _busy ? null : () => setState(() => _dueDate = null),
                child: Text(l10n.teacherClearDueDate),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('reschedule-note'),
            controller: _note,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: l10n.teacherRescheduleNoteHint,
            ),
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
          key: const Key('reschedule-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.teacherRescheduleButton),
        ),
      ],
    );
  }
}

class _CancelAssignmentDialog extends StatefulWidget {
  const _CancelAssignmentDialog({required this.confirm});

  final Future<TeacherAssignmentItem> Function(String? note) confirm;

  @override
  State<_CancelAssignmentDialog> createState() =>
      _CancelAssignmentDialogState();
}

class _CancelAssignmentDialogState extends State<_CancelAssignmentDialog> {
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
    final cleanedNote = _note.text.trim();
    try {
      await widget.confirm(cleanedNote.isEmpty ? null : cleanedNote);
      if (mounted) {
        Navigator.of(context).pop((cancelled: true, apiReason: null));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 || e.statusCode == 409) {
        Navigator.of(context).pop((
          cancelled: false,
          apiReason: e.statusCode == 403
              ? AppLocalizations.of(context).calendarRevoked
              : AppLocalizations.of(context).dashboardAccessChanged,
        ));
      } else {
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
      title: Text(l10n.teacherCancelAssignmentTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.teacherCancelAssignmentConfirm),
          const SizedBox(height: 12),
          TextField(
            key: const Key('cancel-assignment-note'),
            controller: _note,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: l10n.teacherRescheduleNoteHint,
            ),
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
          key: const Key('cancel-assignment-confirm'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.teacherCancelAssignmentButton),
        ),
      ],
    );
  }
}

class TeacherCoverageScreen extends StatefulWidget {
  const TeacherCoverageScreen({super.key});

  @override
  State<TeacherCoverageScreen> createState() => _TeacherCoverageScreenState();
}

class _TeacherCoverageScreenState extends State<TeacherCoverageScreen>
    with _DateFilters {
  static const _games = [
    'stars_not_clouds',
    'watch_the_pond',
    'which_word',
    'copy_the_pattern',
  ];

  List<TeacherClassSummary> _classes = const [];
  String? _classId;
  String? _activity;
  PracticeCoverageSummary? _summary;
  bool _loading = true;
  Object? _error;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _loadInitial();
    }
  }

  Future<void> _loadInitial() async {
    final api = ServicesScope.of(context).api;
    try {
      final classes = await api.teacherClasses();
      if (mounted) {
        setState(() => _classes = classes);
      }
    } on Object {
      // Class dropdown falls back to "All classes" if unavailable.
    }
    if (mounted) await _load();
  }

  @override
  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ServicesScope.of(context).api
          .teacherPracticeCoverage(
            classId: _classId,
            activity: _activity,
            dateFrom: _dateFrom,
            dateTo: _dateTo,
          );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _summary = result;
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final summary = _summary;

    return ColorBlocksPage(
      title: l10n.teacherCoverageTitle,
      onBack: Navigator.of(context).pop,
      maxWidth: 680,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            key: const Key('coverage-class-filter'),
            initialValue: _classId,
            itemHeight: null,
            isExpanded: true,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.teacherCoverageAllClasses),
              ),
              for (final cls in _classes)
                DropdownMenuItem<String?>(value: cls.id, child: Text(cls.name)),
            ],
            onChanged: _loading
                ? null
                : (value) {
                    setState(() => _classId = value);
                    _load();
                  },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            key: const Key('coverage-game-filter'),
            initialValue: _activity,
            itemHeight: null,
            isExpanded: true,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.teacherCoverageAllGames),
              ),
              for (final act in _games)
                DropdownMenuItem<String?>(
                  value: act,
                  child: Text(activityLabel(l10n, act)),
                ),
            ],
            onChanged: _loading
                ? null
                : (value) {
                    setState(() => _activity = value);
                    _load();
                  },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('coverage-date-from'),
                onPressed: _loading ? null : () => _pickDate(isFrom: true),
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  _dateFrom == null
                      ? l10n.auditFilterFromDate
                      : dates.formatMediumDate(_dateFrom!),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('coverage-date-to'),
                onPressed: _loading ? null : () => _pickDate(isFrom: false),
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  _dateTo == null
                      ? l10n.auditFilterToDate
                      : dates.formatMediumDate(_dateTo!),
                ),
              ),
              if (_classId != null ||
                  _activity != null ||
                  _dateFrom != null ||
                  _dateTo != null)
                TextButton(
                  key: const Key('coverage-clear-filters'),
                  onPressed: _loading
                      ? null
                      : () {
                          setState(() {
                            _classId = null;
                            _activity = null;
                            _dateFrom = null;
                            _dateTo = null;
                          });
                          _load();
                        },
                  child: Text(l10n.auditClearFilters),
                ),
            ],
          ),
          const SizedBox(height: 14),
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
          ] else if (summary == null || summary.assignedTotal == 0) ...[
            SafarNotice(
              l10n.teacherCoverageNoData,
              key: const Key('coverage-empty'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.dashboardRefresh),
            ),
          ] else ...[
            Card(
              key: const Key('coverage-summary-card'),
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.teacherCoverageProgress(
                        summary.completedTotal,
                        summary.assignedTotal,
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: summary.assignedTotal == 0
                          ? 0
                          : summary.completedTotal / summary.assignedTotal,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(6),
                      semanticsLabel: l10n.teacherCoverageProgress(
                        summary.completedTotal,
                        summary.assignedTotal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _tag(
                          context,
                          l10n.teacherCoveragePendingCount(
                            summary.pendingTotal,
                          ),
                          SafarColors.lavender,
                        ),
                        if (summary.pastDueTotal > 0)
                          _tag(
                            context,
                            l10n.teacherCoveragePastDueCount(
                              summary.pastDueTotal,
                            ),
                            SafarColors.peach,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Text(
              l10n.teacherCoverageByGame,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final game in summary.byGame)
              Card(
                key: ValueKey('coverage-game-${game.activity}'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(activityLabel(l10n, game.activity)),
                  subtitle: Text(
                    l10n.teacherCoverageProgress(
                      game.completedCount,
                      game.assignedCount,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              l10n.teacherCoverageFollowUps,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (summary.followUps.isEmpty)
              SafarNotice(l10n.teacherCoverageAllCaughtUp)
            else
              for (final item in summary.followUps)
                Card(
                  key: ValueKey('coverage-followup-${item.assignmentId}'),
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (item.isPastDue)
                              _tag(
                                context,
                                l10n.teacherBucketPastDue,
                                SafarColors.peach,
                              ),
                            if (item.className != null)
                              _tag(context, item.className!, SafarColors.ivory),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${item.childName} · ${activityLabel(l10n, item.activity)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (item.dueDate != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${l10n.dashboardDueDate}: ${dates.formatMediumDate(item.dueDate!)}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: SafarColors.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.dashboardRefresh),
            ),
          ],
        ],
      ),
    );
  }
}

Widget _tag(BuildContext context, String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: SafarColors.line),
  ),
  child: Text(label, style: Theme.of(context).textTheme.labelLarge),
);
