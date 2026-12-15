import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

/// The instruction, recovery and result screens around a scripted activity.
class ActivityPage extends StatelessWidget {
  const ActivityPage({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
  });

  final String title;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ColorBlocksPage(
    title: title,
    languageSwitch: false,
    maxWidth: 580,
    body: SafarPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarMark(icon, color),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

/// Reusable play shell shared across scripted activities for instructions,
/// explicit pause/resume, storage-error retry, active play chrome, and results.
class ActivityPlayShell extends StatelessWidget {
  const ActivityPlayShell({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.instructions,
    required this.doneStatus,
    required this.ready,
    required this.paused,
    required this.hasProgress,
    required this.saving,
    required this.hasUnsavedError,
    required this.onStartOrResume,
    required this.onPause,
    required this.onQuit,
    required this.onRetrySave,
    required this.onFinish,
    required this.playBody,
    this.startButtonKey,
    this.stopButtonKey,
    this.finishButtonKey,
    this.showStopInPlay = true,
    this.showSavingSpinnerOnUnsaved = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String instructions;

  /// `'completed'`, `'quit'`, or `null` while active.
  final String? doneStatus;
  final bool ready;
  final bool paused;
  final bool hasProgress;
  final bool saving;
  final bool hasUnsavedError;
  final VoidCallback onStartOrResume;
  final VoidCallback? onPause;
  final VoidCallback onQuit;
  final VoidCallback onRetrySave;
  final VoidCallback onFinish;
  final Widget playBody;
  final Key? startButtonKey;
  final Key? stopButtonKey;
  final Key? finishButtonKey;
  final bool showStopInPlay;
  final bool showSavingSpinnerOnUnsaved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final done = doneStatus != null;
    final showCard =
        done ||
        (hasUnsavedError && (!saving || showSavingSpinnerOnUnsaved)) ||
        (ready && !saving);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (done) {
          onFinish();
        } else {
          onQuit();
        }
      },
      child: showCard
          ? ActivityPage(
              title: switch (doneStatus) {
                'completed' => l10n.gameComplete,
                'quit' => l10n.gameStopped,
                _ => title,
              },
              icon: done ? Icons.check_rounded : icon,
              color: color,
              children: [
                if (done) ...[
                  Text(l10n.starsEffort, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  BigButton(
                    key: finishButtonKey,
                    label: l10n.todayBack,
                    onPressed: onFinish,
                  ),
                ] else if (hasUnsavedError) ...[
                  if (saving)
                    Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: l10n.loadingLabel,
                      ),
                    )
                  else ...[
                    SafarNotice(l10n.starsStorageError, error: true),
                    const SizedBox(height: 12),
                    BigButton(label: l10n.tryAgain, onPressed: onRetrySave),
                  ],
                ] else ...[
                  if (paused)
                    Text(l10n.gamePaused, textAlign: TextAlign.center),
                  Text(instructions, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  BigButton(
                    key: startButtonKey,
                    label: !hasProgress && !paused
                        ? l10n.starsReady
                        : l10n.todayContinue,
                    onPressed: onStartOrResume,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: stopButtonKey,
                    onPressed: onQuit,
                    child: Text(l10n.starsStop),
                  ),
                ],
              ],
            )
          : Theme(
              data: SafarTheme.trial,
              child: Scaffold(
                appBar: AppBar(
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  automaticallyImplyLeading: false,
                  actions: [
                    if (onPause != null)
                      IconButton(
                        key: const Key('activity-pause'),
                        tooltip: l10n.gamePause,
                        onPressed: saving ? null : onPause,
                        icon: const Icon(Icons.pause_rounded),
                      ),
                    const SizedBox(width: 4),
                  ],
                ),
                body: PageBody(
                  children: [
                    _OfflinePlayBanner(l10n: l10n),
                    playBody,
                    if (showStopInPlay) ...[
                      const SizedBox(height: 24),
                      OutlinedButton(
                        key: stopButtonKey,
                        onPressed: saving ? null : onQuit,
                        child: Text(l10n.starsStop),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _OfflinePlayBanner extends StatelessWidget {
  const _OfflinePlayBanner({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final queue = ServicesScope.maybeOf(context)?.queue;
    if (queue == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) {
        final offline =
            queue.consecutiveFailures > 0 ||
            (queue.lastSync != null &&
                !queue.lastSync!.ok &&
                queue.lastSync!.error == ApiErrorKind.network);
        if (!offline) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SafarNotice(
            queue.pendingCount > 0
                ? '${l10n.syncStateFailed} · ${l10n.todaySaved} (${l10n.syncPendingCount(queue.pendingCount)})'
                : l10n.errorNoConnection,
            key: const Key('activity-offline-banner'),
          ),
        );
      },
    );
  }
}
