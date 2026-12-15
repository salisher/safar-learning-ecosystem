import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'dashboard_widgets.dart';
import 'safar_theme.dart';

class TeacherClassesScreen extends StatefulWidget {
  const TeacherClassesScreen({super.key});

  @override
  State<TeacherClassesScreen> createState() => _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends State<TeacherClassesScreen>
    with WidgetsBindingObserver {
  Future<List<TeacherClassSummary>>? _classes;
  static const _lastClassPreference = 'last-class';
  String? _lastClassId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _classes ??= _fetch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<List<TeacherClassSummary>> _fetch() async {
    final services = ServicesScope.of(context);
    final remembered = services.dashboardPreferences.read(_lastClassPreference);
    final classes = await services.api.teacherClasses();
    final lastOpened = await remembered;
    _lastClassId ??= lastOpened;
    final lastClass = classes
        .where((item) => item.id == _lastClassId)
        .firstOrNull;
    return lastClass == null
        ? classes
        : [lastClass, ...classes.where((item) => item.id != lastClass.id)];
  }

  void _refresh() {
    final next = _fetch();
    setState(() {
      _classes = next;
    });
  }

  Future<void> _createClass() async {
    final api = ServicesScope.of(context).api;
    final created = await showDialog<TeacherClassSummary>(
      context: context,
      builder: (_) => _CreateClassDialog(save: api.createTeacherClass),
    );
    if (!mounted || created == null) return;
    _refresh();
    await _openClass(created);
  }

  Future<void> _openClass(TeacherClassSummary item) async {
    _lastClassId = item.id;
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_lastClassPreference, item.id),
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            TeacherClassDetailScreen(classId: item.id, initialName: item.name),
      ),
    );
    if (mounted) _refresh();
  }

  String _classSubtitle(AppLocalizations l10n, TeacherClassSummary item) {
    final active = l10n.teacherClassEligibleCount(item.eligibleCount);
    return [
      if (item.id == _lastClassId) l10n.dashboardLastOpened,
      active,
      if (item.unavailableCount > 0)
        l10n.teacherClassUnavailableCount(item.unavailableCount),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: l10n.teacherClassesTitle,
      onBack: Navigator.of(context).pop,
      details: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.dashboardRefresh),
        ),
      ),
      body: DashboardLoad(
        future: _classes,
        onRetry: _refresh,
        content: (classes) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BigButton(
              key: const Key('teacher-create-class'),
              label: l10n.teacherCreateClass,
              onPressed: _createClass,
            ),
            const SizedBox(height: 12),
            if (classes.isEmpty) SafarNotice(l10n.teacherNoClasses),
            for (final item in classes)
              Card(
                child: ListTile(
                  key: ValueKey('teacher-class-${item.id}'),
                  title: Text(item.name),
                  subtitle: Text(_classSubtitle(l10n, item)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openClass(item),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class TeacherClassDetailScreen extends StatefulWidget {
  const TeacherClassDetailScreen({
    super.key,
    required this.classId,
    required this.initialName,
  });

  final String classId;
  final String initialName;

  @override
  State<TeacherClassDetailScreen> createState() =>
      _TeacherClassDetailScreenState();
}

typedef _ClassWorkspaceData = ({
  TeacherClassDetail detail,
  List<ChildSummary> sharedChildren,
  List<ActivityManifest> games,
});

class _TeacherClassDetailScreenState extends State<TeacherClassDetailScreen>
    with WidgetsBindingObserver {
  Future<_ClassWorkspaceData>? _data;
  bool _accessChanged = false;
  String? _statusBanner;
  bool _removing = false;
  Object? _actionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<_ClassWorkspaceData> _load() async {
    final api = ServicesScope.of(context).api;
    final detail = await api.teacherClassDetail(widget.classId);
    final sharedChildren = await api.myChildren();
    final games = await api.practiceGames();
    return (detail: detail, sharedChildren: sharedChildren, games: games);
  }

  void _refresh() {
    final next = _load();
    setState(() {
      _data = next;
      _actionError = null;
    });
  }

  Future<void> _addLearner(_ClassWorkspaceData data) async {
    final existingIds = {
      for (final member in data.detail.members)
        if (member.childId != null) member.childId!,
    };
    final candidates = [
      for (final child in data.sharedChildren)
        if (!existingIds.contains(child.id)) child,
    ];
    final api = ServicesScope.of(context).api;
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _AddLearnerDialog(
        candidates: candidates,
        add: (childId) => api.addClassMember(widget.classId, childId),
      ),
    );
    if (!mounted || added == null) return;
    setState(() {
      _statusBanner = null;
      if (added == false) _accessChanged = true;
    });
    _refresh();
  }

  Future<void> _assignToClass(_ClassWorkspaceData data) async {
    final eligible = [
      for (final member in data.detail.members)
        if (member.accessAvailable && member.childId != null) member,
    ];
    final api = ServicesScope.of(context).api;
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<({bool accessChanged, String? banner})>(
      context: context,
      builder: (_) => _ClassAssignmentDialog(
        eligibleMembers: eligible,
        games: data.games,
        save: (activity, childIds, dueDate, idempotencyKey) =>
            api.assignGameToClass(
              widget.classId,
              activity: activity,
              childIds: childIds,
              dueDate: dueDate,
              idempotencyKey: idempotencyKey,
            ),
        formatBanner: (batch) => batch.replayed
            ? l10n.teacherAssignedAlreadySent
            : l10n.teacherAssignedSummary(batch.createdCount),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (result.accessChanged) _accessChanged = true;
      _statusBanner = result.banner;
    });
    _refresh();
  }

  Future<void> _removeMember(TeacherClassMember member) async {
    final l10n = AppLocalizations.of(context);
    final api = ServicesScope.of(context).api;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.teacherRemoveFromClass),
        content: Text(l10n.teacherRemoveLearnerConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.teacherRemoveFromClass),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _removing = true;
      _actionError = null;
      _statusBanner = null;
    });
    try {
      await api.removeClassMember(widget.classId, member.id);
      if (mounted) _refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _actionError = e);
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  String _ageBandText(AppLocalizations l10n, String? band) {
    if (band == null || band.isEmpty) return '';
    final parts = band.split(RegExp(r'[_-]'));
    if (parts.length == 2) return l10n.ageBand(parts[0], parts[1]);
    return band;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: widget.initialName,
      onBack: Navigator.of(context).pop,
      details: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: _removing ? null : _refresh,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.dashboardRefresh),
        ),
      ),
      body: DashboardLoad(
        future: _data,
        onRetry: _refresh,
        content: (data) {
          final eligible = [
            for (final member in data.detail.members)
              if (member.accessAvailable && member.childId != null) member,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_accessChanged) ...[
                SafarNotice(l10n.dashboardAccessChanged),
                const SizedBox(height: 12),
              ],
              if (_statusBanner != null) ...[
                SafarPanel(
                  color: SafarColors.mint,
                  child: Text(_statusBanner!),
                ),
                const SizedBox(height: 12),
              ],
              if (_actionError != null) ...[
                SafarNotice(apiErrorMessage(l10n, _actionError!), error: true),
                const SizedBox(height: 12),
              ],
              BigButton(
                key: const Key('class-assign-group'),
                label: l10n.teacherAssignToClass,
                onPressed: _removing || eligible.isEmpty || data.games.isEmpty
                    ? null
                    : () => _assignToClass(data),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('class-add-learner'),
                onPressed: _removing ? null : () => _addLearner(data),
                icon: const Icon(Icons.person_add_outlined),
                label: Text(l10n.teacherAddLearner),
              ),
              const SizedBox(height: 16),
              if (data.detail.members.isEmpty)
                SafarNotice(l10n.teacherClassNoLearners),
              for (final member in data.detail.members)
                member.accessAvailable
                    ? _eligibleMemberCard(context, l10n, member)
                    : _unavailableMemberCard(context, l10n, member),
            ],
          );
        },
      ),
    );
  }

  Widget _eligibleMemberCard(
    BuildContext context,
    AppLocalizations l10n,
    TeacherClassMember member,
  ) {
    final ageText = _ageBandText(l10n, member.ageBand);
    return Card(
      key: ValueKey('class-member-${member.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              member.childName ?? '',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (ageText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                ageText,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            const SizedBox(height: 12),
            if (member.assignments.isEmpty)
              Text(
                l10n.dashboardNoAssignments,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              )
            else
              for (final item in member.assignments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        item.completed
                            ? Icons.check_circle_outline
                            : Icons.event_note,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activityLabel(l10n, item.activity),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              assignmentSummary(context, item),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: SafarColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: ValueKey('remove-member-${member.id}'),
                onPressed: _removing ? null : () => _removeMember(member),
                child: Text(l10n.teacherRemoveFromClass),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unavailableMemberCard(
    BuildContext context,
    AppLocalizations l10n,
    TeacherClassMember member,
  ) {
    return Card(
      key: ValueKey('class-member-unavailable-${member.id}'),
      color: SafarColors.sand,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lock_outline),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.teacherLearnerUnavailableTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.teacherLearnerUnavailableBody,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: ValueKey('remove-member-${member.id}'),
                onPressed: _removing ? null : () => _removeMember(member),
                child: Text(l10n.teacherRemoveFromClass),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateClassDialog extends StatefulWidget {
  const _CreateClassDialog({required this.save});

  final Future<TeacherClassSummary> Function(String name) save;

  @override
  State<_CreateClassDialog> createState() => _CreateClassDialogState();
}

class _CreateClassDialogState extends State<_CreateClassDialog> {
  final _name = TextEditingController();
  bool _busy = false;
  bool _blank = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cleaned = _name.text.trim();
    if (cleaned.isEmpty) {
      setState(() => _blank = true);
      return;
    }
    setState(() {
      _busy = true;
      _blank = false;
      _error = null;
    });
    try {
      final created = await widget.save(cleaned);
      if (mounted) Navigator.of(context).pop(created);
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
    return AlertDialog(
      title: Text(l10n.teacherCreateClass),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('create-class-name'),
            controller: _name,
            enabled: !_busy,
            maxLength: 120,
            decoration: InputDecoration(
              hintText: l10n.teacherClassNameHint,
              errorText: _blank ? l10n.teacherClassNameRequired : null,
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
          key: const Key('create-class-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.teacherCreateClass),
        ),
      ],
    );
  }
}

class _AddLearnerDialog extends StatefulWidget {
  const _AddLearnerDialog({required this.candidates, required this.add});

  final List<ChildSummary> candidates;
  final Future<TeacherClassMember> Function(String childId) add;

  @override
  State<_AddLearnerDialog> createState() => _AddLearnerDialogState();
}

class _AddLearnerDialogState extends State<_AddLearnerDialog> {
  String? _selectedId;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.candidates.isNotEmpty) {
      _selectedId = widget.candidates.first.id;
    }
  }

  Future<void> _submit() async {
    final childId = _selectedId;
    if (childId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.add(childId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted && const {403, 404}.contains(e.statusCode)) {
        Navigator.of(context).pop(false);
      } else if (mounted) {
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
      title: Text(l10n.teacherAddLearner),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.candidates.isEmpty)
            SafarNotice(l10n.teacherNoMoreLearners)
          else
            for (final child in widget.candidates)
              ListTile(
                key: ValueKey('add-learner-option-${child.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _selectedId == child.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: Text(child.name),
                onTap: _busy
                    ? null
                    : () => setState(() => _selectedId = child.id),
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
        if (widget.candidates.isNotEmpty)
          FilledButton(
            key: const Key('add-learner-submit'),
            onPressed: _busy || _selectedId == null ? null : _submit,
            child: Text(l10n.teacherAddLearner),
          ),
      ],
    );
  }
}

class _ClassAssignmentDialog extends StatefulWidget {
  const _ClassAssignmentDialog({
    required this.eligibleMembers,
    required this.games,
    required this.save,
    required this.formatBanner,
  });

  final List<TeacherClassMember> eligibleMembers;
  final List<ActivityManifest> games;
  final Future<ClassAssignmentBatchResult> Function(
    String activity,
    List<String> childIds,
    DateTime? dueDate,
    String idempotencyKey,
  )
  save;
  final String Function(ClassAssignmentBatchResult batch) formatBanner;

  @override
  State<_ClassAssignmentDialog> createState() => _ClassAssignmentDialogState();
}

class _ClassAssignmentDialogState extends State<_ClassAssignmentDialog> {
  static const _uuid = Uuid();

  String? _game;
  DateTime? _due;
  late final Set<String> _selectedChildIds = {
    for (final member in widget.eligibleMembers)
      if (member.childId != null) member.childId!,
  };

  /// Reused across retries of the same payload so transient network failures
  /// never create duplicate assignments; regenerated whenever the teacher
  /// edits the chosen game, learners, or due date.
  String _idempotencyKey = _uuid.v4();
  bool _busy = false;
  bool _emptySelection = false;
  Object? _error;

  void _resetKeyOnEdit() {
    _idempotencyKey = _uuid.v4();
  }

  Future<void> _submit() async {
    if (_selectedChildIds.isEmpty) {
      setState(() => _emptySelection = true);
      return;
    }
    setState(() {
      _busy = true;
      _emptySelection = false;
      _error = null;
    });
    final orderedIds = [
      for (final member in widget.eligibleMembers)
        if (member.childId != null &&
            _selectedChildIds.contains(member.childId))
          member.childId!,
    ];
    try {
      final batch = await widget.save(
        _game!,
        orderedIds,
        _due,
        _idempotencyKey,
      );
      if (mounted) {
        Navigator.of(context)
            .pop((accessChanged: false, banner: widget.formatBanner(batch)));
      }
    } on ApiException catch (e) {
      if (mounted && const {403, 404}.contains(e.statusCode)) {
        Navigator.of(context).pop((accessChanged: true, banner: null));
      } else if (mounted) {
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
      title: Text(l10n.teacherAssignToClass),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: const Key('group-assign-game'),
            isExpanded: true,
            decoration: InputDecoration(hintText: l10n.dashboardGame),
            items: [
              for (final game in widget.games)
                DropdownMenuItem(
                  value: game.activity,
                  child: Text(activityLabel(l10n, game.activity)),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() {
                    _game = value;
                    _resetKeyOnEdit();
                  }),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final now = DateUtils.dateOnly(DateTime.now());
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: _due ?? now,
                      firstDate: now,
                      lastDate: DateTime(now.year + 2),
                      cancelText: l10n.dashboardCancel,
                    );
                    if (mounted && selected != null) {
                      setState(() {
                        _due = selected;
                        _resetKeyOnEdit();
                      });
                    }
                  },
            icon: const Icon(Icons.calendar_today),
            label: Text(
              _due == null
                  ? l10n.dashboardDueOptional
                  : MaterialLocalizations.of(context).formatMediumDate(_due!),
            ),
          ),
          if (_due != null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _due = null;
                      _resetKeyOnEdit();
                    }),
              child: Text(l10n.dashboardClearDate),
            ),
          const SizedBox(height: 16),
          Text(
            l10n.teacherSelectLearners,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          for (final member in widget.eligibleMembers)
            if (member.childId != null)
              CheckboxListTile(
                key: ValueKey('group-assign-child-${member.childId}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _selectedChildIds.contains(member.childId),
                title: Text(member.childName ?? ''),
                onChanged: _busy
                    ? null
                    : (checked) => setState(() {
                        if (checked == true) {
                          _selectedChildIds.add(member.childId!);
                        } else {
                          _selectedChildIds.remove(member.childId!);
                        }
                        _emptySelection = false;
                        _resetKeyOnEdit();
                      }),
              ),
          if (_emptySelection) ...[
            const SizedBox(height: 8),
            SafarNotice(l10n.teacherSelectOneLearner, error: true),
          ],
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
          key: const Key('group-assign-submit'),
          onPressed: _game == null || _busy ? null : _submit,
          child: Text(l10n.dashboardAssign),
        ),
      ],
    );
  }
}
