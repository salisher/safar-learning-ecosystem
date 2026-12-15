import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'dashboard_widgets.dart';
import 'safar_theme.dart';
import 'teacher_classes_screen.dart';
import 'teacher_extensions_screens.dart';
import 'therapist_extensions_tabs.dart';
import 'speech_reviews_tab.dart';

class UnconfirmedRoleScreen extends StatefulWidget {
  const UnconfirmedRoleScreen({super.key});

  @override
  State<UnconfirmedRoleScreen> createState() => _UnconfirmedRoleScreenState();
}

class _UnconfirmedRoleScreenState extends State<UnconfirmedRoleScreen> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      await ServicesScope.of(context).auth.restore();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ServicesScope.of(context).auth;
    return ColorBlocksPage(
      title: l10n.appTitle,
      maxWidth: 520,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarNotice(l10n.dashboardRoleUnavailable),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _checking ? null : _check),
          TextButton(onPressed: auth.signOut, child: Text(l10n.signOut)),
        ],
      ),
    );
  }
}

class StaffDashboard extends StatefulWidget {
  const StaffDashboard({super.key, required this.role});

  final String role;

  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard>
    with WidgetsBindingObserver {
  Future<List<ChildSummary>>? _roster;
  static const _lastChildPreference = 'last-child';
  String? _lastChildId;
  Set<String>? _previousChildren;
  bool _accessChanged = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _roster ??= _fetch();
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

  Future<List<ChildSummary>> _fetch() async {
    final services = ServicesScope.of(context);
    final remembered = services.dashboardPreferences.read(_lastChildPreference);
    final result = await services.api.myChildren();
    final lastOpened = await remembered;
    _lastChildId ??= lastOpened;
    final ids = result.map((child) => child.id).toSet();
    if (_previousChildren?.difference(ids).isNotEmpty ?? false)
      _accessChanged = true;
    _previousChildren = ids;
    final lastChild = result
        .where((child) => child.id == _lastChildId)
        .firstOrNull;
    return lastChild == null
        ? result
        : [lastChild, ...result.where((child) => child.id != lastChild.id)];
  }

  void _refresh() {
    final roster = _fetch();
    setState(() {
      _roster = roster;
    });
  }

  Future<void> _open(ChildSummary child) async {
    _lastChildId = child.id;
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_lastChildPreference, child.id),
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _StaffChildScreen(child: child, role: widget.role),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openClasses() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const TeacherClassesScreen()),
    );
    if (mounted) _refresh();
  }

  Future<void> _openCalendar() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const TeacherCalendarScreen()),
    );
    if (mounted) _refresh();
  }

  Future<void> _openCoverage() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const TeacherCoverageScreen()),
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ServicesScope.of(context).auth;
    return ColorBlocksPage(
      title: dashboardRole(l10n, widget.role),
      details: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: auth.signOut,
          icon: const Icon(Icons.logout),
          label: Text(l10n.signOut),
        ),
      ),
      body: DashboardLoad(
        future: _roster,
        onRetry: _refresh,
        content: (children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.role == 'teacher') ...[
              BigButton(
                key: const Key('teacher-open-classes'),
                label: l10n.teacherClassesTitle,
                onPressed: _openClasses,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('teacher-open-calendar'),
                    onPressed: _openCalendar,
                    icon: const Icon(Icons.event_note_outlined),
                    label: Text(l10n.teacherCalendarTitle),
                  ),
                  OutlinedButton.icon(
                    key: const Key('teacher-open-coverage'),
                    onPressed: _openCoverage,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: Text(l10n.teacherCoverageTitle),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                l10n.teacherSharedLearnersTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
            ],
            if (_accessChanged) SafarNotice(l10n.dashboardAccessChanged),
            if (children.isEmpty) SafarNotice(l10n.dashboardNoChildren),
            for (final child in children)
              Card(
                child: ListTile(
                  key: ValueKey('staff-child-${child.id}'),
                  title: Text(child.name),
                  subtitle: child.id == _lastChildId
                      ? Text(l10n.dashboardLastOpened)
                      : null,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(child),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.dashboardRefresh),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TherapistSection { review, goals, notes, speech }

class _StaffChildScreen extends StatefulWidget {
  const _StaffChildScreen({required this.child, required this.role});
  final ChildSummary child;
  final String role;

  @override
  State<_StaffChildScreen> createState() => _StaffChildScreenState();
}

class _StaffChildScreenState extends State<_StaffChildScreen>
    with WidgetsBindingObserver {
  Future<
    ({List<PracticeAssignment> assignments, List<ActivityManifest> games})
  >?
  _teaching;
  Future<PracticeReview>? _review;
  _TherapistSection _therapistTab = _TherapistSection.review;
  bool _therapistContextStarted = false;
  bool _therapistContextReady = false;
  String get _therapistTabPreference => 'therapist-tab.${widget.child.id}';

  bool get _isTeacher => widget.role == 'teacher';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isTeacher) {
      _teaching ??= _loadTeaching();
    } else if (!_therapistContextStarted) {
      _therapistContextStarted = true;
      unawaited(_restoreTherapistTab());
    }
  }

  Future<void> _restoreTherapistTab() async {
    final saved = await ServicesScope.of(context).dashboardPreferences
        .read(_therapistTabPreference);
    if (!mounted) return;
    setState(() {
      _therapistTab =
          _TherapistSection.values
              .where((tab) => tab.name == saved)
              .firstOrNull ??
          _TherapistSection.review;
      _therapistContextReady = true;
      if (_therapistTab == _TherapistSection.review) _review ??= _loadReview();
    });
  }

  void _selectTherapistTab(_TherapistSection tab) {
    if (_therapistTab == tab) return;
    setState(() {
      _therapistTab = tab;
      if (tab == _TherapistSection.review) _review ??= _loadReview();
    });
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_therapistTabPreference, tab.name),
    );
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

  Future<({List<PracticeAssignment> assignments, List<ActivityManifest> games})>
  _loadTeaching() async {
    final api = ServicesScope.of(context).api;
    final assignments = await api.assignments(widget.child.id);
    return (assignments: assignments, games: await api.practiceGames());
  }

  Future<PracticeReview> _loadReview() =>
      ServicesScope.of(context).api.practiceReview(widget.child.id);

  void _refresh() {
    setState(() {
      if (_isTeacher) {
        _teaching = _loadTeaching();
      } else {
        _review = _loadReview();
      }
    });
  }

  Future<void> _assign(List<ActivityManifest> games) async {
    final api = ServicesScope.of(context).api;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _AssignmentDialog(
        games: games,
        save: (activity, dueDate) =>
            api.assignGame(widget.child.id, activity, dueDate),
      ),
    );
    if (mounted && result != null) _refresh();
  }

  Future<void> _override(List<PlanModuleWeight> current) async {
    final api = ServicesScope.of(context).api;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _OverrideDialog(
        current: current,
        save: (modules, reason) =>
            api.overridePlan(widget.child.id, modules, reason),
      ),
    );
    if (mounted && result != null) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: _isTeacher ? l10n.dashboardAssignments : l10n.dashboardReview,
      onBack: Navigator.of(context).pop,
      details: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.dashboardRefresh),
        ),
      ),
      body: _isTeacher
          ? DashboardLoad(
              future: _teaching,
              onRetry: _refresh,
              content: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.child.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  BigButton(
                    label: l10n.dashboardAssign,
                    onPressed: data.games.isEmpty
                        ? null
                        : () => _assign(data.games),
                  ),
                  const SizedBox(height: 12),
                  if (data.games.isEmpty) SafarNotice(l10n.progressPlanEmpty),
                  if (data.assignments.isEmpty)
                    SafarNotice(l10n.dashboardNoAssignments),
                  for (final item in data.assignments)
                    Card(
                      child: ListTile(
                        title: Text(activityLabel(l10n, item.activity)),
                        subtitle: Text(assignmentSummary(context, item)),
                        leading: Icon(
                          item.completed
                              ? Icons.check_circle_outline
                              : Icons.event_note,
                        ),
                      ),
                    ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.child.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const Key('therapist-tab-review'),
                      label: Text(l10n.therapistTabReview),
                      selected: _therapistTab == _TherapistSection.review,
                      onSelected: _therapistContextReady
                          ? (_) => _selectTherapistTab(_TherapistSection.review)
                          : null,
                    ),
                    ChoiceChip(
                      key: const Key('therapist-tab-goals'),
                      label: Text(l10n.therapistTabGoals),
                      selected: _therapistTab == _TherapistSection.goals,
                      onSelected: _therapistContextReady
                          ? (_) => _selectTherapistTab(_TherapistSection.goals)
                          : null,
                    ),
                    ChoiceChip(
                      key: const Key('therapist-tab-notes'),
                      label: Text(l10n.therapistTabNotes),
                      selected: _therapistTab == _TherapistSection.notes,
                      onSelected: _therapistContextReady
                          ? (_) => _selectTherapistTab(_TherapistSection.notes)
                          : null,
                    ),
                    ChoiceChip(
                      key: const Key('therapist-tab-speech'),
                      label: Text(l10n.speechReviewsTitle),
                      selected: _therapistTab == _TherapistSection.speech,
                      onSelected: _therapistContextReady
                          ? (_) => _selectTherapistTab(_TherapistSection.speech)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_therapistContextReady)
                  Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: l10n.loadingLabel,
                    ),
                  )
                else if (_therapistTab == _TherapistSection.review)
                  DashboardLoad(
                    future: _review,
                    onRetry: _refresh,
                    content: _reviewBody,
                  )
                else if (_therapistTab == _TherapistSection.goals)
                  TherapistGoalsTab(childId: widget.child.id)
                else if (_therapistTab == _TherapistSection.notes)
                  TherapistNotesTab(childId: widget.child.id)
                else
                  SpeechReviewsTab(childId: widget.child.id),
              ],
            ),
    );
  }

  Widget _reviewBody(PracticeReview review) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final current = review.history.where((plan) => plan.active).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scores(
          l10n.dashboardBaseline,
          review.baseline,
          l10n.dashboardNoScores,
        ),
        const SizedBox(height: 12),
        _scores(
          review.recheckAt == null
              ? l10n.dashboardLatestRecheck
              : '${l10n.dashboardLatestRecheck} · ${dates.formatMediumDate(review.recheckAt!.toLocal())}',
          review.recheck,
          review.recheckAt == null
              ? l10n.dashboardNoRecheck
              : l10n.dashboardNoScores,
        ),
        const SizedBox(height: 12),
        SafarPanel(
          color: SafarColors.lavender,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.progressPlanTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (current == null || current.modules.isEmpty)
                Text(l10n.progressPlanEmpty)
              else
                _planDetails(current),
              const SizedBox(height: 12),
              BigButton(
                label: l10n.dashboardOverride,
                onPressed: () => _override(current?.modules ?? const []),
              ),
            ],
          ),
        ),
        if (review.history.any((plan) => !plan.active)) ...[
          const SizedBox(height: 12),
          Text(
            l10n.dashboardPlanHistory,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final plan in review.history.where((plan) => !plan.active))
            Card(
              child: ExpansionTile(
                title: Text(l10n.dashboardPlanVersion(plan.version)),
                subtitle: Text(dates.formatMediumDate(plan.date.toLocal())),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: _planDetails(plan),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _scores(String title, List<PracticeScore> scores, String empty) =>
      SafarPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (scores.isEmpty) Text(empty),
            for (final score in scores)
              ListTile(
                dense: true,
                title: Text(
                  _dimension(AppLocalizations.of(context), score.dimension),
                ),
                trailing: Text('${score.score.round()} / 100'),
              ),
          ],
        ),
      );

  Widget _planDetails(PlanVersion plan) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in plan.modules)
          Text(
            '${moduleLabel(l10n, item.module)} · ${(item.weight * 100).round()}%',
          ),
        if (plan.reason != null) Text(plan.reason!),
      ],
    );
  }
}

String _dimension(AppLocalizations l10n, String dimension) =>
    switch (dimension) {
      'sustained_attention' => l10n.skillAttention,
      'impulse_control' => l10n.skillPause,
      'working_memory' => l10n.skillRemember,
      'auditory_comprehension' => l10n.skillListen,
      'reading_comprehension' => l10n.skillRead,
      'speech_perception' => l10n.skillSounds,
      'emotion_recognition' => l10n.skillFeelings,
      'social_problem_solving' => l10n.skillChoices,
      'self_confidence' => l10n.skillKeepTrying,
      'articulation' => l10n.skillSpeak,
      'expressive_language' => l10n.skillExpress,
      _ => l10n.skillConversation,
    };

class _AssignmentDialog extends StatefulWidget {
  const _AssignmentDialog({required this.games, required this.save});
  final List<ActivityManifest> games;
  final Future<void> Function(String, DateTime?) save;

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  String? _game;
  DateTime? _due;
  bool _busy = false;
  Object? _error;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save(_game!, _due);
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
      title: Text(l10n.dashboardAssign),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.dashboardGame),
            items: [
              for (final game in widget.games)
                DropdownMenuItem(
                  value: game.activity,
                  child: Text(activityLabel(l10n, game.activity)),
                ),
            ],
            onChanged: _busy ? null : (value) => setState(() => _game = value),
          ),
          const SizedBox(height: 12),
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
                    if (mounted && selected != null)
                      setState(() => _due = selected);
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
              onPressed: _busy ? null : () => setState(() => _due = null),
              child: Text(l10n.dashboardClearDate),
            ),
          if (_error != null)
            SafarNotice(apiErrorMessage(l10n, _error!), error: true),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          onPressed: _game == null || _busy ? null : _save,
          child: Text(l10n.dashboardAssign),
        ),
      ],
    );
  }
}

class _OverrideDialog extends StatefulWidget {
  const _OverrideDialog({required this.current, required this.save});
  final List<PlanModuleWeight> current;
  final Future<void> Function(List<PlanModuleWeight>, String) save;

  @override
  State<_OverrideDialog> createState() => _OverrideDialogState();
}

class _OverrideDialogState extends State<_OverrideDialog> {
  static const modules = [
    'focus_attention',
    'speech_language',
    'social_emotional',
    'confidence_builder',
    'routine_sensory',
  ];
  final _reason = TextEditingController();
  late final Map<String, TextEditingController> _weights = {
    for (final module in modules)
      module: TextEditingController(
        text:
            widget.current
                .where((item) => item.module == module)
                .map((item) => (item.weight * 100).toStringAsFixed(2))
                .firstOrNull ??
            '',
      ),
  };
  bool _busy = false;
  bool _invalid = false;
  bool _blankReason = false;
  Object? _error;

  @override
  void dispose() {
    _reason.dispose();
    for (final controller in _weights.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final reason = _reason.text.trim();
    final selected = {
      for (final entry in _weights.entries)
        if (entry.value.text.trim().isNotEmpty)
          entry.key: double.tryParse(entry.value.text.replaceAll(',', '.')),
    };
    final total = selected.values.fold(
      0.0,
      (sum, weight) => sum + (weight ?? 0),
    );
    _blankReason = reason.isEmpty;
    _invalid =
        selected.isEmpty ||
        !total.isFinite ||
        selected.values.any((weight) => weight == null || weight <= 0) ||
        (total - 100).abs() > 0.02;
    if (_invalid || _blankReason) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save([
        for (final entry in selected.entries)
          PlanModuleWeight(module: entry.key, weight: entry.value! / total),
      ], reason);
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
      scrollable: true,
      title: Text(l10n.dashboardOverride),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.dashboardWeightsHint),
          for (final module in modules)
            TextField(
              controller: _weights[module],
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: moduleLabel(l10n, module),
                suffixText: '%',
              ),
            ),
          if (_invalid) SafarNotice(l10n.dashboardWeightsHint, error: true),
          const SizedBox(height: 8),
          TextField(
            key: const Key('override-reason'),
            controller: _reason,
            enabled: !_busy,
            maxLength: 1000,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: l10n.dashboardReason,
              errorText: _blankReason ? l10n.dashboardReasonRequired : null,
            ),
          ),
          if (_error != null)
            SafarNotice(apiErrorMessage(l10n, _error!), error: true),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(l10n.dashboardSave),
        ),
      ],
    );
  }
}
