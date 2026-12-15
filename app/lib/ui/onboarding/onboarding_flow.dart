import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../onboarding/onboarding_controller.dart';
import '../../services.dart';
import '../color_blocks_page.dart';
import '../common.dart';
import '../safar_theme.dart';
import 'labels.dart';
import 'onboarding_steps.dart';

/// The onboarding flow (PROJECT.md §6, PRD FR-1 to FR-4): one question per screen,
/// a progress line, back allowed, answers saved as a draft on the device.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.controller,
    required this.onDone,
    this.onLeave,
  });

  final OnboardingController controller;

  /// Called after the server accepted the answers.
  final FutureOr<void> Function(OnboardingResult result) onDone;

  /// Called for "back" on the first question; null when there's nowhere to go
  /// (the first child, right after sign-in).
  final VoidCallback? onLeave;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final _scroll = ScrollController();
  OnboardingStep? _lastStep;
  bool _saving = false;

  OnboardingController get c => widget.controller;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final services = ServicesScope.of(context);
    setState(() => _saving = true);
    try {
      final result = await c.submit(
        locale: services.locale.language.locale.toLanguageTag(),
      );
      if (mounted && result != null) await widget.onDone(result);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _issueText(AppLocalizations l10n, StepIssue? issue) =>
      switch (issue) {
        null => null,
        StepIssue.termsRequired => l10n.onbConsentTermsRequired,
        StepIssue.guardianNameRequired => l10n.onbGuardianNameRequired,
        StepIssue.relationshipRequired => l10n.onbChoiceRequired,
        StepIssue.childNameRequired => l10n.onbChildNameRequired,
        StepIssue.dateOfBirthRequired => l10n.onbDobRequired,
        StepIssue.ageOutsideRange => l10n.onbDobOutOfRange,
        StepIssue.choiceRequired => l10n.onbChoiceRequired,
        StepIssue.schoolRequired => l10n.onbSchoolRequired,
        StepIssue.languagesRequired => l10n.onbLanguagesRequired,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (_lastStep != c.step) {
          _lastStep = c.step;
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }
        final steps = c.steps;
        final position = c.index + 1;
        final isReview = c.step == OnboardingStep.review;
        final submitting = _saving || c.submitStatus == SubmitStatus.submitting;
        final messages = <String>[
          ?_issueText(l10n, c.shownIssue),
          if (c.step != OnboardingStep.review)
            for (final error in c.serverErrors[c.step] ?? const <FieldError>[])
              if (translatedOnboardingError(l10n, error) == null) error.message,
          if (isReview && c.submitStatus == SubmitStatus.failed) ...[
            if (c.serverErrors.isNotEmpty)
              l10n.onbSubmitNeedsLook
            else if (c.submitError != null) ...[
              apiErrorMessage(l10n, ApiException(c.submitError!)),
              if (c.submitError == ApiErrorKind.network) l10n.offlineSetupSaved,
            ],
            for (final error
                in c.serverErrors[OnboardingStep.review] ??
                    const <FieldError>[])
              translatedOnboardingError(l10n, error) ?? error.message,
          ],
        ];
        final canGoBack = !c.isFirst || widget.onLeave != null;
        final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
        final visibleHeight = MediaQuery.sizeOf(context).height - keyboardInset;
        final shortKeyboardView = keyboardInset > 0 && visibleHeight < 210;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || submitting) return;
            if (!c.back()) widget.onLeave?.call();
          },
          child: Scaffold(
            appBar: shortKeyboardView
                ? null
                : AppBar(
                    automaticallyImplyLeading: false,
                    title: Text(
                      c.forSibling ? l10n.onbAddChildTitle : l10n.appTitle,
                    ),
                    actions: const [LanguageSwitch(), SizedBox(width: 8)],
                  ),
            body: SafeArea(
              child: Column(
                children: [
                  LinearProgressIndicator(
                    key: const Key('onb-progress'),
                    value: position / steps.length,
                    minHeight: 6,
                    semanticsLabel: l10n.onbProgress(position, steps.length),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SafarPanel(
                                color: isReview
                                    ? SafarColors.lavender
                                    : SafarColors.mint,
                                child: Row(
                                  children: [
                                    Icon(
                                      isReview
                                          ? Icons.fact_check_rounded
                                          : Icons.edit_note_rounded,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          l10n.onbProgress(
                                            position,
                                            steps.length,
                                          ),
                                          key: const Key('onb-position'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (c.restoredFromDraft) ...[
                                SafarPanel(
                                  key: const Key('onb-draft-restored'),
                                  color: SafarColors.sand,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 12,
                                    runSpacing: 8,
                                    children: [
                                      Text(l10n.onbDraftRestored),
                                      TextButton(
                                        key: const Key('onb-discard-draft'),
                                        onPressed: submitting
                                            ? null
                                            : () => unawaited(c.discardDraft()),
                                        child: Text(l10n.onbDiscardDraft),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (c.optionsFailed) ...[
                                SafarPanel(
                                  key: const Key('onb-options-failed'),
                                  color: SafarColors.peach,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 12,
                                    runSpacing: 8,
                                    children: [
                                      Text(l10n.errorNoConnection),
                                      OutlinedButton(
                                        key: const Key('onb-reload-options'),
                                        onPressed: submitting
                                            ? null
                                            : () => unawaited(c.loadOptions()),
                                        child: Text(l10n.onbReloadOptions),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              SafarPanel(
                                child: ExcludeFocus(
                                  excluding: submitting,
                                  child: IgnorePointer(
                                    ignoring: submitting,
                                    child: KeyedSubtree(
                                      key: ValueKey(c.step),
                                      child: OnboardingStepView(controller: c),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (messages.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: visibleHeight * .2,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: SafarNotice(
                            messages.join('\n'),
                            key: const Key('onb-message'),
                            error: true,
                          ),
                        ),
                      ),
                    ),
                  if (!shortKeyboardView)
                    _BottomBar(
                      back: canGoBack && !submitting
                          ? () {
                              if (!c.back()) widget.onLeave?.call();
                            }
                          : null,
                      skip: c.isOptional && !submitting ? c.skip : null,
                      primaryLabel: isReview
                          ? (c.submitStatus == SubmitStatus.failed &&
                                    c.serverErrors.isEmpty &&
                                    c.submitError == ApiErrorKind.network
                                ? l10n.reconnectAndSave
                                : l10n.onbSubmit)
                          : l10n.onbNext,
                      primaryKey: Key(isReview ? 'onb-submit' : 'onb-next'),
                      busy: submitting,
                      primary: isReview ? _submit : c.next,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.back,
    required this.skip,
    required this.primaryLabel,
    required this.primaryKey,
    required this.primary,
    required this.busy,
  });

  final VoidCallback? back;
  final VoidCallback? skip;
  final String primaryLabel;
  final Key primaryKey;
  final VoidCallback primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: SafarColors.ivory,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Row(
              children: [
                if (back != null)
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('onb-back'),
                      onPressed: back,
                      child: Text(l10n.onbBack),
                    ),
                  ),
                if (skip != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextButton(
                      key: const Key('onb-skip'),
                      onPressed: skip,
                      child: Text(l10n.onbSkip),
                    ),
                  ),
                ],
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: BigButton(
                    key: primaryKey,
                    label: primaryLabel,
                    busy: busy,
                    busyLabel: l10n.onbSaving,
                    onPressed: primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
