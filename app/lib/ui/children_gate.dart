import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../children_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../onboarding/onboarding_controller.dart';
import '../services.dart';
import 'avatar_badge.dart';
import 'child_edit_screen.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'home_screen.dart';
import 'onboarding/labels.dart';
import 'onboarding/onboarding_flow.dart';
import 'safar_theme.dart';
import 'settings_screen.dart';
import 'sharing_screen.dart';
import 'week1_progress_screen.dart';

/// After sign-in: onboarding when there are no children yet, otherwise "who is
/// playing?", then the playing child's home.
class ChildrenGate extends StatelessWidget {
  const ChildrenGate({super.key});

  @override
  Widget build(BuildContext context) {
    final services = ServicesScope.of(context);
    final children = services.children;
    return ListenableBuilder(
      listenable: children,
      builder: (context, _) {
        switch (children.status) {
          case ChildrenStatus.idle:
          case ChildrenStatus.loading:
            if (children.children.isEmpty) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
          case ChildrenStatus.failed:
            return _LoadFailed(
              error: children.error,
              onSignOut: services.auth.signOut,
              onRetry: () async {
                final auth = services.auth;
                if (auth.user == null) await auth.restore();
                if (auth.status == AuthStatus.signedIn) {
                  await children.refresh();
                }
              },
            );
          case ChildrenStatus.loaded:
            break;
        }
        if (children.children.isEmpty) {
          return const _FirstChildOnboarding();
        }
        final playing = children.playing;
        if (playing != null) {
          return HomeScreen(key: ValueKey(playing.id), child: playing);
        }
        return const ChildPickerScreen();
      },
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({
    required this.onRetry,
    required this.onSignOut,
    this.error,
  });

  final VoidCallback onRetry;
  final VoidCallback onSignOut;
  final ApiErrorKind? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final queue = ServicesScope.of(context).queue;
    final forbidden = error == ApiErrorKind.forbidden;
    return ColorBlocksPage(
      title: l10n.appTitle,
      maxWidth: 520,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarMark(
            forbidden ? Icons.lock_outline_rounded : Icons.cloud_off_rounded,
            SafarColors.peach,
          ),
          const SizedBox(height: 16),
          SafarNotice(
            forbidden ? l10n.accessRoleError : l10n.errorNoConnection,
            key: const Key('children-failed'),
            error: true,
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('children-retry'),
            label: l10n.tryAgain,
            onPressed: onRetry,
          ),
          if (forbidden) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('children-failed-sign-out'),
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded),
              label: Text(l10n.signOut),
            ),
          ],
          if (queue != null) ...[
            const SizedBox(height: 16),
            SyncStatusPanel(queue: queue),
          ],
        ],
      ),
    );
  }
}

/// Builds an [OnboardingController] for the signed-in user and shows the flow.
class OnboardingHost extends StatefulWidget {
  const OnboardingHost({
    super.key,
    required this.forSibling,
    required this.onDone,
    this.onLeave,
  });

  final bool forSibling;
  final VoidCallback onDone;
  final VoidCallback? onLeave;

  @override
  State<OnboardingHost> createState() => _OnboardingHostState();
}

class _OnboardingHostState extends State<OnboardingHost> {
  OnboardingController? _controller;
  bool _starting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_starting) {
      _starting = true;
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    final services = ServicesScope.of(context);
    final user = services.auth.user;
    if (user == null) return;
    final controller = OnboardingController(
      api: services.api,
      store: services.onboardingStore,
      userId: user.id,
      phone: user.phone,
      forSibling: widget.forSibling,
    );
    await controller.load();
    if (!mounted) {
      controller.dispose();
      return;
    }
    setState(() => _controller = controller);
    unawaited(controller.prefillGuardian());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _done(OnboardingResult result) async {
    final services = ServicesScope.of(context);
    await services.locale.suggestFromHomeLanguages(
      _controller!.answers.homeLanguages,
    );
    await services.children.refresh();
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return OnboardingFlow(
      controller: controller,
      onDone: _done,
      onLeave: widget.onLeave,
    );
  }
}

class _FirstChildOnboarding extends StatelessWidget {
  const _FirstChildOnboarding();

  @override
  Widget build(BuildContext context) =>
      OnboardingHost(forSibling: false, onDone: () {});
}

class ChildPickerScreen extends StatefulWidget {
  const ChildPickerScreen({super.key});

  @override
  State<ChildPickerScreen> createState() => _ChildPickerScreenState();
}

class _ChildPickerScreenState extends State<ChildPickerScreen> {
  bool _hasSiblingDraft = false;
  bool _checkedDraft = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedDraft) {
      _checkedDraft = true;
      unawaited(_checkSiblingDraft());
    }
  }

  Future<void> _checkSiblingDraft() async {
    final services = ServicesScope.of(context);
    final userId = services.auth.user?.id;
    if (userId == null) return;
    final draft = await services.onboardingStore.readDraft(userId);
    if (!mounted) return;
    setState(() => _hasSiblingDraft = draft != null && draft.forSibling);
  }

  Future<void> _addChild(BuildContext context) async {
    final navigator = Navigator.of(context);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => OnboardingHost(
          forSibling: true,
          onDone: navigator.pop,
          onLeave: navigator.pop,
        ),
      ),
    );
    if (mounted) unawaited(_checkSiblingDraft());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final services = ServicesScope.of(context);
    return ListenableBuilder(
      listenable: services.children,
      builder: (context, _) => _build(context, l10n, services),
    );
  }

  Widget _build(
    BuildContext context,
    AppLocalizations l10n,
    Services services,
  ) {
    final kids = services.children.children;
    final isGuardian = services.auth.user?.role == 'guardian';
    const colors = [SafarColors.mint, SafarColors.peach, SafarColors.lavender];
    return ColorBlocksPage(
      title: l10n.pickerTitle,
      body: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final tileWidth = width < 500 ? width : (width - 16) / 2;
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final (index, child) in kids.indexed)
                    SizedBox(
                      width: tileWidth,
                      child: _ChildCard(
                        child: child,
                        color: colors[index % colors.length],
                        onTap: () => services.children.play(child),
                        onSharing: isGuardian
                            ? () => openSharing(context, child)
                            : null,
                        onProgress: isGuardian
                            ? () => openWeek1Progress(context, child)
                            : null,
                        onEdit: isGuardian
                            ? () => openChildEdit(context, child)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('add-child'),
                icon: Icon(
                  _hasSiblingDraft
                      ? Icons.edit_note_rounded
                      : Icons.add_rounded,
                ),
                label: Text(
                  _hasSiblingDraft
                      ? l10n.pickerResumeChild
                      : l10n.pickerAddChild,
                ),
                onPressed: () => unawaited(_addChild(context)),
              ),
              TextButton(
                key: const Key('picker-settings'),
                onPressed: () => openSettings(context),
                child: Text(l10n.settingsTitle),
              ),
              TextButton(
                key: const Key('picker-sign-out'),
                onPressed: services.auth.signOut,
                child: Text(l10n.signOut),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.child,
    required this.color,
    required this.onTap,
    this.onProgress,
    this.onEdit,
    this.onSharing,
  });

  final ChildSummary child;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onProgress;
  final VoidCallback? onEdit;
  final VoidCallback? onSharing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('child-${child.id}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  AvatarBadge(avatar: child.avatar, size: 68, monochrome: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(child.name, style: theme.textTheme.titleLarge),
                        Text(l10n.ageBandLabel(child.ageBand)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: SafarColors.navy,
                  ),
                ],
              ),
            ),
          ),
          if (onProgress != null || onEdit != null || onSharing != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onSharing != null)
                    OutlinedButton.icon(
                      key: ValueKey('sharing-${child.id}'),
                      onPressed: onSharing,
                      icon: const Icon(Icons.group_outlined),
                      label: Text(l10n.dashboardSharing),
                    ),
                  if (onSharing != null)
                    FilledButton.icon(
                      key: ValueKey('play-next-${child.id}'),
                      onPressed: onTap,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.dashboardPlayNext),
                    ),
                  if (onEdit != null)
                    OutlinedButton.icon(
                      key: Key('edit-child-${child.id}'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: SafarColors.ivory,
                        foregroundColor: SafarColors.navy,
                      ),
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: onEdit,
                      label: Text(l10n.editProfileButton),
                    ),
                  if (onProgress != null)
                    FilledButton.icon(
                      key: Key('view-progress-${child.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: SafarColors.ivory,
                        foregroundColor: SafarColors.navy,
                      ),
                      icon: const Icon(Icons.bar_chart_rounded),
                      onPressed: onProgress,
                      label: Text(
                        l10n.viewProgress,
                        textAlign: TextAlign.center,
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
