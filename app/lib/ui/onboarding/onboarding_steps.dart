import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../config.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../onboarding/onboarding_answers.dart';
import '../../onboarding/onboarding_controller.dart';
import '../avatar_badge.dart';
import '../common.dart';
import 'labels.dart';

/// The question for [OnboardingController.step].
class OnboardingStepView extends StatelessWidget {
  const OnboardingStepView({super.key, required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return switch (c.step) {
      OnboardingStep.consent => _ConsentStep(c),
      OnboardingStep.guardian => _GuardianStep(c),
      OnboardingStep.childName => _ChildNameStep(c),
      OnboardingStep.dateOfBirth => _DateOfBirthStep(c),
      OnboardingStep.area => _OptionsStep(
        c,
        title: (l) => l.onbAreaTitle,
        keys: (o) => o.areas,
        label: (l, k) => l.area(k),
        selected: c.answers.area,
        onSelect: (k) => c.update((a) => a.area = k),
      ),
      OnboardingStep.schooling => _SingleChoiceStep(
        title: AppLocalizations.of(context).onbSchoolingTitle,
        choices: const ['school', 'home_school'],
        label: (k) => AppLocalizations.of(context).schooling(k),
        selected: c.answers.schooling,
        onSelect: (k) => c.update((a) => a.schooling = k),
      ),
      OnboardingStep.school => _SchoolStep(c),
      OnboardingStep.grade => _OptionsStep(
        c,
        title: (l) => l.onbGradeTitle,
        keys: (o) => o.grades,
        label: (l, k) => l.grade(k),
        selected: c.answers.grade,
        onSelect: (k) => c.update((a) => a.grade = k),
      ),
      OnboardingStep.homeLanguages => _LanguagesStep(c),
      OnboardingStep.gender => _OptionsStep(
        c,
        title: (l) => l.onbGenderTitle,
        help: (l) => l.onbOptionalHelp,
        keys: (o) => o.genders,
        label: (l, k) => l.gender(k),
        selected: c.answers.gender,
        onSelect: (k) => c.update((a) => a.gender = k),
      ),
      OnboardingStep.avatar => _AvatarStep(c),
      OnboardingStep.review => _ReviewStep(c),
    };
  }
}

class QuestionTitle extends StatelessWidget {
  const QuestionTitle(this.text, {super.key, this.help});

  final String text;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(text, style: theme.textTheme.headlineSmall),
          ),
          if (help != null) ...[
            const SizedBox(height: 8),
            Text(help!, style: theme.textTheme.bodyLarge),
          ],
        ],
      ),
    );
  }
}

/// A big, full-width choice tile.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.multi = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = multi
        ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
        : (selected ? Icons.radio_button_checked : Icons.radio_button_off);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: !multi,
        child: Material(
          color: selected ? scheme.primaryContainer : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(mark, color: scheme.primary),
                    const SizedBox(width: 12),
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(label, style: const TextStyle(fontSize: 20)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SingleChoiceStep extends StatelessWidget {
  const _SingleChoiceStep({
    required this.title,
    required this.choices,
    required this.label,
    required this.selected,
    required this.onSelect,
    this.help,
  });

  final String title;
  final String? help;
  final List<String> choices;
  final String Function(String key) label;
  final String? selected;
  final void Function(String key) onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(title, help: help),
        for (final k in choices)
          ChoiceTile(
            key: Key('choice-$k'),
            label: label(k),
            selected: selected == k,
            onTap: () => onSelect(k),
          ),
      ],
    );
  }
}

/// A single choice from one of the server's option lists.
class _OptionsStep extends StatelessWidget {
  const _OptionsStep(
    this.c, {
    required this.title,
    required this.keys,
    required this.label,
    required this.selected,
    required this.onSelect,
    this.help,
  });

  final OnboardingController c;
  final String Function(AppLocalizations l) title;
  final String Function(AppLocalizations l)? help;
  final List<String> Function(OnboardingOptions o) keys;
  final String Function(AppLocalizations l, String key) label;
  final String? selected;
  final void Function(String key) onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = c.options;
    if (options == null) return _OptionsPending(c, title: title(l10n));
    return _SingleChoiceStep(
      title: title(l10n),
      help: help?.call(l10n),
      choices: keys(options),
      label: (k) => label(l10n, k),
      selected: selected,
      onSelect: onSelect,
    );
  }
}

class _OptionsPending extends StatelessWidget {
  const _OptionsPending(this.c, {required this.title});

  final OnboardingController c;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(title),
        if (c.optionsFailed) ...[
          Text(l10n.onbOptionsFailed, key: const Key('options-failed')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: c.loadOptions, child: Text(l10n.tryAgain)),
        ] else
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _ConsentStep extends StatelessWidget {
  const _ConsentStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final a = c.answers;
    Widget toggle(
      String key,
      String title,
      String help,
      bool value,
      void Function(OnboardingAnswers a, bool v) set,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        color: value ? Theme.of(context).colorScheme.primaryContainer : null,
        child: SwitchListTile(
          key: Key(key),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          title: Text(title, style: const TextStyle(fontSize: 20)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(help, style: const TextStyle(fontSize: 16)),
          ),
          value: value,
          onChanged: (v) => c.update((a) => set(a, v)),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // CONTENT: plain-language drafts; the terms of use and privacy notice they
        // refer to are not written yet.
        QuestionTitle(l10n.onbConsentTitle, help: l10n.onbConsentIntro),
        toggle(
          'consent-terms',
          l10n.onbConsentTerms,
          l10n.onbConsentTermsHelp,
          a.consentTerms,
          (a, v) => a.consentTerms = v,
        ),
        toggle(
          'consent-audio',
          l10n.onbConsentAudio,
          l10n.onbConsentAudioHelp,
          a.consentAudio,
          (a, v) => a.consentAudio = v,
        ),
        toggle(
          'consent-video',
          l10n.onbConsentVideo,
          l10n.onbConsentVideoHelp,
          a.consentVideo,
          (a, v) => a.consentVideo = v,
        ),
        toggle(
          'consent-teacher',
          l10n.onbConsentTeacher,
          l10n.onbConsentTeacherHelp,
          a.consentTeacherShare,
          (a, v) => a.consentTeacherShare = v,
        ),
      ],
    );
  }
}

/// A text answer whose field keeps its own controller across rebuilds.
class _TextAnswer extends StatefulWidget {
  const _TextAnswer({
    super.key,
    required this.initial,
    required this.onChanged,
    this.label,
  });

  final String initial;
  final String? label;
  final ValueChanged<String> onChanged;

  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void didUpdateWidget(covariant _TextAnswer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial &&
        _controller.text != widget.initial) {
      _controller.value = TextEditingValue(
        text: widget.initial,
        selection: TextSelection.collapsed(offset: widget.initial.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: TextField(
        controller: _controller,
        textCapitalization: TextCapitalization.words,
        maxLength: 100,
        style: const TextStyle(fontSize: 24),
        decoration: InputDecoration(labelText: widget.label, counterText: ''),
        onChanged: widget.onChanged,
      ),
    );
  }
}

class _FieldMessages extends StatelessWidget {
  const _FieldMessages(this.controller, this.fields);

  final OnboardingController controller;
  final Set<String> fields;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final errors = controller.serverErrors[controller.step] ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final error in errors)
          if (fields.contains(error.path.firstOrNull))
            if (translatedOnboardingError(l10n, error) case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

class _GuardianStep extends StatelessWidget {
  const _GuardianStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = c.options;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbGuardianTitle),
        _TextAnswer(
          key: const Key('guardian-name'),
          label: l10n.onbGuardianName,
          initial: c.answers.guardianName,
          onChanged: (v) => c.update((a) => a.guardianName = v),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.onbGuardianRelationship,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (options == null)
          _OptionsPending(c, title: '')
        else
          for (final k in options.relationships)
            ChoiceTile(
              key: Key('choice-$k'),
              label: l10n.relationship(k),
              selected: c.answers.guardianRelationship == k,
              onTap: () => c.update((a) => a.guardianRelationship = k),
            ),
      ],
    );
  }
}

class _ChildNameStep extends StatelessWidget {
  const _ChildNameStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbChildNameTitle),
        _TextAnswer(
          key: const Key('child-name'),
          initial: c.answers.childName,
          label: l10n.onbReviewChild,
          onChanged: (v) => c.update((a) => a.childName = v),
        ),
      ],
    );
  }
}

class _DateOfBirthStep extends StatelessWidget {
  const _DateOfBirthStep(this.c);

  final OnboardingController c;

  Future<void> _pick(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    // Only dates that give an age of 5 to 12 today.
    final first = DateTime(
      today.year - maxSupportedAge - 1,
      today.month,
      today.day + 1,
    );
    final last = DateTime(today.year - minSupportedAge, today.month, today.day);
    final current = c.answers.dateOfBirth;
    final initial =
        current != null && !current.isBefore(first) && !current.isAfter(last)
        ? current
        : DateTime(today.year - 8, today.month, 1);
    final picked = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDate: initial,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      c.update((a) => a.dateOfBirth = DateUtils.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dob = c.answers.dateOfBirth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbDobTitle, help: l10n.onbDobHelp),
        if (dob != null) ...[
          Text(
            MaterialLocalizations.of(context).formatFullDate(dob),
            key: const Key('dob-value'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
        ],
        OutlinedButton.icon(
          key: const Key('dob-pick'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            textStyle: const TextStyle(fontSize: 20),
          ),
          icon: const Icon(Icons.calendar_month),
          label: Text(dob == null ? l10n.onbDobPick : l10n.onbDobChange),
          onPressed: () => _pick(context),
        ),
        _FieldMessages(c, const {'date_of_birth'}),
      ],
    );
  }
}

class _SchoolStep extends StatefulWidget {
  const _SchoolStep(this.c);

  final OnboardingController c;

  @override
  State<_SchoolStep> createState() => _SchoolStepState();
}

class _SchoolStepState extends State<_SchoolStep> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<SchoolOption>? _results;
  bool _failed = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    final c = widget.c;
    if (c.answers.schoolId != null) {
      c.update((a) {
        a.schoolId = null;
        a.schoolName = '';
      });
    }
    setState(() {
      _results = null;
      _failed = false;
    });
    if (text.trim().runes.length < AppConfig.schoolSearchMinLength) return;
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final options = await widget.c.api.onboardingOptions(schoolQuery: text);
        if (!mounted || _query.text != text) return;
        setState(() {
          _results = options.schools;
          _failed = false;
        });
      } on ApiException {
        if (mounted && _query.text == text) setState(() => _failed = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = widget.c;
    final a = c.answers;
    if (a.schoolIsNew) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuestionTitle(l10n.onbSchoolTitle),
          _TextAnswer(
            key: const Key('school-new-name'),
            label: l10n.onbSchoolNewName,
            initial: a.schoolName,
            onChanged: (v) => c.update((a) => a.schoolName = v),
          ),
          _FieldMessages(c, const {'school_name'}),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('school-back-to-search'),
            onPressed: () => c.update((a) {
              a.schoolIsNew = false;
              a.schoolName = '';
            }),
            child: Text(l10n.onbSchoolBackToSearch),
          ),
        ],
      );
    }
    final results = _results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbSchoolTitle),
        TextField(
          key: const Key('school-search'),
          controller: _query,
          style: const TextStyle(fontSize: 20),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: l10n.onbSchoolSearch,
          ),
          onChanged: _search,
        ),
        _FieldMessages(c, const {'school_id', 'school_name'}),
        const SizedBox(height: 16),
        if (_failed)
          Text(l10n.errorNoConnection)
        else if (results != null && results.isEmpty)
          Text(l10n.onbSchoolNoResults, key: const Key('school-no-results'))
        else if (results != null)
          for (final s in results.take(AppConfig.schoolDisplayLimit))
            ChoiceTile(
              key: Key('school-${s.id}'),
              label: s.name,
              selected: a.schoolId == s.id,
              onTap: () => c.update((a) {
                a.schoolId = s.id;
                a.schoolName = s.name;
              }),
            ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('school-not-listed'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          onPressed: () => c.update((a) {
            a.schoolIsNew = true;
            a.schoolId = null;
            a.schoolName = _query.text.trim();
          }),
          child: Text(l10n.onbSchoolNotListed, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

class _LanguagesStep extends StatelessWidget {
  const _LanguagesStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = c.options;
    if (options == null) {
      return _OptionsPending(c, title: l10n.onbLanguagesTitle);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbLanguagesTitle, help: l10n.onbLanguagesHelp),
        for (final k in options.languages)
          ChoiceTile(
            key: Key('choice-$k'),
            multi: true,
            label: l10n.language(k),
            selected: c.answers.homeLanguages.contains(k),
            onTap: () => c.update((a) {
              a.homeLanguages = a.homeLanguages.contains(k)
                  ? [...a.homeLanguages.where((x) => x != k)]
                  : [...a.homeLanguages, k];
            }),
          ),
      ],
    );
  }
}

class _AvatarStep extends StatelessWidget {
  const _AvatarStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = c.options;
    if (options == null) return _OptionsPending(c, title: l10n.onbAvatarTitle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(
          l10n.onbAvatarTitle,
          help: '${l10n.onbAvatarHelp} ${l10n.onbOptionalHelp}',
        ),
        for (final k in options.avatars)
          ChoiceTile(
            key: Key('choice-$k'),
            label: l10n.avatar(k),
            leading: AvatarBadge(avatar: k, size: 44),
            selected: c.answers.avatar == k,
            onTap: () => c.update((a) => a.avatar = k),
          ),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep(this.c);

  final OnboardingController c;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final a = c.answers;
    String yesNo(bool v) => v ? l10n.onbYes : l10n.onbNo;
    String or(String? v) => (v == null || v.isEmpty) ? l10n.onbNotGiven : v;
    final rows = <(String, String, OnboardingStep?)>[
      (l10n.onbReviewPhone, ltrIsolate(c.phone), null),
      (
        l10n.onbReviewConsent,
        l10n.onbConsentSummary(
          yesNo(a.consentTerms),
          yesNo(a.consentAudio),
          yesNo(a.consentVideo),
          yesNo(a.consentTeacherShare),
        ),
        OnboardingStep.consent,
      ),
      if (c.steps.contains(OnboardingStep.guardian))
        (
          l10n.onbReviewGuardian,
          [
            a.guardianName.trim(),
            if (a.guardianRelationship != null)
              l10n.relationship(a.guardianRelationship!),
          ].join(Directionality.of(context) == TextDirection.rtl ? '، ' : ', '),
          OnboardingStep.guardian,
        ),
      (l10n.onbReviewChild, a.childName.trim(), OnboardingStep.childName),
      (
        l10n.onbReviewDob,
        a.dateOfBirth == null
            ? l10n.onbNotGiven
            : MaterialLocalizations.of(context).formatFullDate(a.dateOfBirth!),
        OnboardingStep.dateOfBirth,
      ),
      (
        l10n.onbReviewArea,
        a.area == null ? l10n.onbNotGiven : l10n.area(a.area!),
        OnboardingStep.area,
      ),
      (
        l10n.onbReviewSchooling,
        a.attendsSchool
            ? or(a.schoolName.trim())
            : (a.schooling == null
                  ? l10n.onbNotGiven
                  : l10n.schooling(a.schooling!)),
        OnboardingStep.schooling,
      ),
      if (a.attendsSchool)
        (
          l10n.onbReviewGrade,
          a.grade == null ? l10n.onbNotGiven : l10n.grade(a.grade!),
          OnboardingStep.grade,
        ),
      (
        l10n.onbReviewLanguages,
        a.homeLanguages
            .map(l10n.language)
            .join(
              Directionality.of(context) == TextDirection.rtl ? '، ' : ', ',
            ),
        OnboardingStep.homeLanguages,
      ),
      (
        l10n.onbReviewGender,
        a.gender == null ? l10n.onbNotGiven : l10n.gender(a.gender!),
        OnboardingStep.gender,
      ),
      (
        l10n.onbReviewAvatar,
        a.avatar == null ? l10n.onbNotGiven : l10n.avatar(a.avatar!),
        OnboardingStep.avatar,
      ),
    ];
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionTitle(l10n.onbReviewTitle),
        for (final (label, value, step) in rows)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.labelLarge),
                        const SizedBox(height: 2),
                        Text(value, style: theme.textTheme.titleMedium),
                        if (step != null && c.serverErrors.containsKey(step))
                          Text(
                            c.serverErrors[step]!
                                .map(
                                  (e) =>
                                      translatedOnboardingError(l10n, e) ??
                                      e.message,
                                )
                                .join(' '),
                            style: TextStyle(color: theme.colorScheme.tertiary),
                          ),
                      ],
                    ),
                  ),
                  if (step != null)
                    TextButton(
                      key: Key('review-edit-${step.name}'),
                      onPressed: () => c.goTo(step),
                      child: Text(l10n.onbReviewEdit),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
