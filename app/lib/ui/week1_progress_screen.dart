import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'guardian_history_screen.dart';
import 'safar_theme.dart';
import 'settings_screen.dart';
import 'sharing_screen.dart';

void openWeek1Progress(BuildContext context, ChildSummary child) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => Week1ProgressScreen(child: child)),
  );
}

class _ProgressOverview {
  const _ProgressOverview({
    required this.progress,
    this.schedule,
    this.scheduleUnavailable = false,
    this.plan,
    this.planUnavailable = false,
  });

  final Week1Progress progress;
  final TodaySchedule? schedule;
  final bool scheduleUnavailable;
  final PracticePlan? plan;
  final bool planUnavailable;
}

class Week1ProgressScreen extends StatefulWidget {
  const Week1ProgressScreen({super.key, required this.child});

  final ChildSummary child;

  @override
  State<Week1ProgressScreen> createState() => _Week1ProgressScreenState();
}

class _Week1ProgressScreenState extends State<Week1ProgressScreen> {
  Future<_ProgressOverview>? _overview;
  Future<List<RecentActivity>>? _recent;

  Future<_ProgressOverview> _load() async {
    final api = ServicesScope.of(context).api;
    final progress = await api.week1Progress(widget.child.id);
    final week1Complete =
        progress.totalDays > 0 &&
        progress.completedDayIndices.length >= progress.totalDays;

    TodaySchedule? schedule;
    var scheduleUnavailable = false;
    try {
      schedule = await api.today(widget.child.id);
    } on ApiException catch (e) {
      if (e.statusCode != 404) scheduleUnavailable = true;
    }

    PracticePlan? plan;
    var planUnavailable = false;
    final shouldFetchPlan =
        week1Complete ||
        schedule?.phase == 'plan' ||
        schedule?.phase == 'recheck';
    if (shouldFetchPlan) {
      try {
        plan = await api.plan(widget.child.id);
      } on ApiException {
        planUnavailable = true;
      }
    }

    return _ProgressOverview(
      progress: progress,
      schedule: schedule,
      scheduleUnavailable: scheduleUnavailable,
      plan: plan,
      planUnavailable: planUnavailable,
    );
  }

  void _reload() {
    setState(() {
      _overview = _load();
      _recent = _loadRecent();
    });
  }

  Future<List<RecentActivity>> _loadRecent() async {
    try {
      return await ServicesScope.of(context).api
          .recentActivities(widget.child.id);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  void _openToday() {
    ServicesScope.of(context).children.play(widget.child);
    Navigator.of(context).pop();
  }

  int _nextIncompleteDay(Week1Progress progress) {
    for (var day = 1; day <= progress.totalDays; day++) {
      if (!progress.completedDayIndices.contains(day)) return day;
    }
    return progress.totalDays;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overview ??= _load();
    _recent ??= _loadRecent();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final queue = ServicesScope.of(context).queue;
    return ColorBlocksPage(
      title: l10n.week1ProgressTitle,
      subtitle: Text(widget.child.name),
      onBack: Navigator.of(context).pop,
      body: FutureBuilder<_ProgressOverview>(
        future: _overview,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(semanticsLabel: l10n.loadingLabel),
                  const SizedBox(height: 12),
                  Text(l10n.progressLoading, textAlign: TextAlign.center),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafarNotice(
                  apiErrorMessage(l10n, snapshot.error!),
                  error: true,
                ),
                const SizedBox(height: 16),
                BigButton(label: l10n.tryAgain, onPressed: _reload),
                if (queue != null) ...[
                  const SizedBox(height: 12),
                  SyncStatusPanel(queue: queue, showWhenClear: true),
                ],
              ],
            );
          }

          final data = snapshot.requireData;
          final progress = data.progress;
          final schedule = data.schedule;
          final week1Complete =
              progress.totalDays > 0 &&
              progress.completedDayIndices.length >= progress.totalDays;
          final isRecheck = schedule?.phase == 'recheck';
          final nextAction = isRecheck
              ? l10n.progressNextRecheck(
                  schedule!.recheckSequence ?? 1,
                  schedule.activities.length,
                )
              : (schedule?.phase == 'plan' || week1Complete)
              ? l10n.progressNextPlan
              : l10n.progressNextWeek1(
                  schedule?.dayIndex ?? _nextIncompleteDay(progress),
                );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafarPanel(
                key: const Key('progress-next-action'),
                color: isRecheck ? SafarColors.peach : SafarColors.mint,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.progressNextTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.progressDaysSummary(
                        progress.completedDayIndices.length,
                        progress.totalDays,
                      ),
                      key: const Key('progress-days-summary'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress.totalDays == 0
                          ? 0
                          : progress.completedDayIndices.length /
                                progress.totalDays,
                    ),
                    const SizedBox(height: 12),
                    Text(nextAction),
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.icon(
                        key: const Key('progress-open-today'),
                        onPressed: _openToday,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(l10n.progressOpenToday),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _recentCard(context),
              if (isRecheck) ...[
                const SizedBox(height: 12),
                _recheckCard(context, l10n, schedule!),
              ],
              if (schedule != null) ...[
                const SizedBox(height: 12),
                _activitiesCard(context, l10n, schedule),
              ] else if (data.scheduleUnavailable) ...[
                const SizedBox(height: 12),
                SafarNotice(
                  l10n.progressScheduleUnavailable,
                  key: const Key('progress-schedule-unavailable'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OutlinedButton(
                    onPressed: _reload,
                    child: Text(l10n.tryAgain),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _planCard(
                context,
                l10n,
                week1Complete: week1Complete,
                plan: data.plan,
                unavailable: data.planUnavailable,
              ),
              const SizedBox(height: 16),
              if (progress.completedDayIndices.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SafarPanel(
                    color: SafarColors.lavender,
                    child: Text(l10n.week1NoDays),
                  ),
                ),
              for (var day = 1; day <= progress.totalDays; day++)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: progress.completedDayIndices.contains(day)
                      ? SafarColors.mint
                      : SafarColors.paper,
                  child: ListTile(
                    key: Key('progress-day-$day'),
                    leading: Icon(
                      progress.completedDayIndices.contains(day)
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                    ),
                    title: Text(l10n.week1Day(day)),
                    subtitle: Text(
                      progress.completedDayIndices.contains(day)
                          ? l10n.week1Complete
                          : l10n.week1NotComplete,
                    ),
                  ),
                ),
              if (queue != null) ...[
                const SizedBox(height: 8),
                SyncStatusPanel(queue: queue, showWhenClear: true),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _recentCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    return SafarPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.dashboardRecent,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          FutureBuilder<List<RecentActivity>>(
            future: _recent,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return Text(l10n.loadingLabel);
              if (snapshot.hasError)
                return Text(apiErrorMessage(l10n, snapshot.error!));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (snapshot.requireData.isEmpty)
                    Text(l10n.dashboardNoRecent),
                  for (final activity in snapshot.requireData)
                    ListTile(
                      dense: true,
                      title: Text(activityLabel(l10n, activity.activity)),
                      subtitle: Text(
                        dates.formatMediumDate(activity.completedAt.toLocal()),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('progress-open-history'),
                onPressed: () => openGuardianHistory(context, widget.child),
                icon: const Icon(Icons.history_rounded),
                label: Text(l10n.historyTitle),
              ),
              TextButton(
                onPressed: () => openSharing(context, widget.child),
                child: Text(l10n.dashboardSharing),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recheckCard(
    BuildContext context,
    AppLocalizations l10n,
    TodaySchedule schedule,
  ) {
    return SafarPanel(
      key: const Key('progress-recheck-card'),
      color: SafarColors.peach,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.progressRecheckTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.progressRecheckCount(
              schedule.finishedActivities.length,
              schedule.activities.length,
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _activitiesCard(
    BuildContext context,
    AppLocalizations l10n,
    TodaySchedule schedule,
  ) {
    final finished = schedule.finishedActivities.toSet();
    final suggested = schedule.activities
        .where(
          (activity) =>
              !finished.contains(activity) && isPlayableWeek1Game(activity),
        )
        .toSet();
    final upcoming = schedule.activities.where(
      (activity) =>
          !finished.contains(activity) && !suggested.contains(activity),
    );
    return SafarPanel(
      key: const Key('progress-activities-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (finished.isNotEmpty)
            _activityGroup(
              context,
              l10n.progressFinishedActivities,
              finished,
              Icons.check_circle_outline_rounded,
            ),
          _activityGroup(
            context,
            l10n.progressSuggestedGames,
            suggested,
            Icons.play_circle_outline_rounded,
            empty: l10n.progressNoGames,
          ),
          if (upcoming.isNotEmpty)
            _activityGroup(
              context,
              l10n.progressUpcomingActivities,
              upcoming,
              Icons.calendar_today_outlined,
            ),
          if (schedule.reoffer.isNotEmpty) ...[
            const Divider(height: 20),
            Text(
              l10n.progressOptionalPractice,
              key: const Key('progress-reoffers'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final activity in schedule.reoffer)
                  Chip(label: Text(activityLabel(l10n, activity))),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _activityGroup(
    BuildContext context,
    String title,
    Iterable<String> activities,
    IconData icon, {
    String? empty,
  }) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (activities.isEmpty && empty != null) Text(empty),
          for (final activity in activities)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(activityLabel(l10n, activity))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _planCard(
    BuildContext context,
    AppLocalizations l10n, {
    required bool week1Complete,
    required PracticePlan? plan,
    required bool unavailable,
  }) {
    final modules = plan?.modules ?? const <PlanModuleWeight>[];
    return SafarPanel(
      key: const Key('progress-plan-card'),
      color: SafarColors.lavender,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.progressPracticeAreas,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          if (!week1Complete && plan == null)
            Text(l10n.progressPlanLocked)
          else if (unavailable) ...[
            Text(l10n.progressPlanUnavailable),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: OutlinedButton(
                onPressed: _reload,
                child: Text(l10n.tryAgain),
              ),
            ),
          ] else if (modules.isEmpty)
            Text(l10n.progressPlanEmpty)
          else
            for (final item in modules)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        moduleLabel(l10n, item.module),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
