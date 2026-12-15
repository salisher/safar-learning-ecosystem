import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../events/event_queue.dart';
import '../l10n/gen/app_localizations.dart';
import '../locale_controller.dart';
import '../services.dart';
import 'speak_this_line_screen.dart';
import 'color_blocks_page.dart';
import 'safar_theme.dart';

void openSettings(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = ServicesScope.of(context);
    final locale = services.locale;
    final comfort = services.comfort;
    return ColorBlocksPage(
      title: l10n.settingsTitle,
      onBack: Navigator.of(context).pop,
      languageSwitch: false,
      maxWidth: 620,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.languageLabel,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                for (final (language, label) in [
                  (AppLanguage.english, l10n.languageEnglish),
                  (AppLanguage.urdu, l10n.languageUrdu),
                  (AppLanguage.romanUrdu, l10n.languageRomanUrdu),
                ])
                  Semantics(
                    selected: language == locale.language,
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      selected: language == locale.language,
                      selectedTileColor: SafarColors.mint,
                      leading: Icon(
                        language == locale.language
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                      ),
                      title: Text(label),
                      onTap: () => locale.set(language),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: comfort,
            builder: (context, _) {
              final prefs = comfort.prefs;
              return SafarPanel(
                key: const Key('comfort-settings-panel'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.comfortTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      key: const Key('pref-calm-mode'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.comfortCalmMode),
                      subtitle: Text(l10n.comfortCalmModeHelp),
                      value: prefs.calmMode,
                      onChanged: (v) => unawaited(comfort.setCalmMode(v)),
                    ),
                    SwitchListTile(
                      key: const Key('pref-reduced-motion'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.comfortReducedMotion),
                      subtitle: Text(l10n.comfortReducedMotionHelp),
                      value: prefs.reducedMotion,
                      onChanged: (v) => unawaited(comfort.setReducedMotion(v)),
                    ),
                    SwitchListTile(
                      key: const Key('pref-large-text'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.comfortLargeText),
                      subtitle: Text(l10n.comfortLargeTextHelp),
                      value: prefs.largeText,
                      onChanged: (v) => unawaited(comfort.setLargeText(v)),
                    ),
                    SwitchListTile(
                      key: const Key('pref-sound-enabled'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.comfortSound),
                      subtitle: Text(l10n.comfortSoundHelp),
                      value: prefs.soundEnabled,
                      onChanged: (v) => unawaited(comfort.setSoundEnabled(v)),
                    ),
                  ],
                ),
              );
            },
          ),
          if (services.queue case final queue?) ...[
            const SizedBox(height: 16),
            SyncStatusPanel(queue: queue, showWhenClear: true),
          ],
          if (kDebugMode && services.children.playing != null) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                key: const Key('settings-debug-voice-check'),
                leading: const Icon(Icons.mic_none_rounded),
                title: Text(l10n.debugVoiceCheckTitle),
                subtitle: Text(l10n.debugVoiceCheckSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => SpeakThisLineScreen(
                      childId: services.children.playing!.id,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: services.auth.signOut,
            icon: const Icon(Icons.logout_rounded),
            label: Text(l10n.signOut),
          ),
        ],
      ),
    );
  }
}

class SyncStatusPanel extends StatelessWidget {
  const SyncStatusPanel({
    super.key,
    required this.queue,
    this.showWhenClear = false,
    this.hasLocalPending = false,
    this.isSendingLocal = false,
    this.localError,
    this.onRetry,
    this.retryButtonKey,
  });

  final EventQueue queue;
  final bool showWhenClear;
  final bool hasLocalPending;
  final bool isSendingLocal;
  final ApiErrorKind? localError;
  final VoidCallback? onRetry;
  final Key? retryButtonKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: queue,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final pendingCount = queue.pendingCount;
      final pending = pendingCount > 0 || hasLocalPending;
      final held = queue.parkedCount > 0;
      final busy = queue.isSyncing || isSendingLocal;
      final syncedRecently =
          !pending && !held && !busy && queue.lastSync?.ok == true;
      if (!showWhenClear && !pending && !held && !busy && !syncedRecently) {
        return const SizedBox.shrink();
      }

      final queueError = queue.lastSync?.ok == false
          ? queue.lastSync!.error
          : null;
      final errorKind = localError ?? (pendingCount > 0 ? queueError : null);
      final issue = pending && errorKind != null;
      final networkIssue = issue && errorKind == ApiErrorKind.network;

      final (badge, icon, color) = busy
          ? (l10n.syncStateSending, Icons.sync_rounded, SafarColors.lavender)
          : networkIssue
          ? (
              l10n.syncStateWaiting,
              Icons.cloud_off_rounded,
              SafarColors.lavender,
            )
          : issue
          ? (l10n.syncStateFailed, Icons.cloud_off_rounded, SafarColors.peach)
          : pending
          ? (l10n.syncStateSaved, Icons.save_rounded, SafarColors.lavender)
          : held
          ? (l10n.syncStateHeld, Icons.info_outline_rounded, SafarColors.peach)
          : (l10n.syncStateSynced, Icons.cloud_done_rounded, SafarColors.mint);

      final message = busy
          ? l10n.syncSending
          : networkIssue
          ? l10n.todaySaved
          : issue
          ? l10n.syncUnavailable
          : pendingCount > 0
          ? l10n.syncPendingCount(pendingCount)
          : pending
          ? l10n.syncPending
          : held
          ? l10n.syncHeld
          : syncedRecently
          ? l10n.syncAllDone
          : l10n.syncClear;

      return SafarPanel(
        key: const Key('sync-status-panel'),
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        l10n.syncTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                Container(
                  key: const Key('sync-status-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SafarColors.ivory,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Semantics(liveRegion: true, child: Text(message)),
            if (held && (pending || busy)) ...[
              const SizedBox(height: 4),
              Text(l10n.syncHeld),
            ],
            if (pending || busy) ...[
              const SizedBox(height: 8),
              if (busy)
                LinearProgressIndicator(semanticsLabel: l10n.syncSending)
              else
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OutlinedButton(
                    key: retryButtonKey ?? const Key('sync-retry-button'),
                    onPressed: onRetry ?? () => unawaited(queue.syncNow()),
                    child: Text(
                      networkIssue
                          ? l10n.reconnectAndSync
                          : issue
                          ? l10n.tryAgain
                          : l10n.syncNow,
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}
