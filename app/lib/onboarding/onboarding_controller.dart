import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'onboarding_answers.dart';
import 'onboarding_store.dart';

/// The onboarding questions, in order (PROJECT.md §6; never add one without a
/// decision-log reason, rule #10).
enum OnboardingStep {
  consent,
  guardian,
  childName,
  dateOfBirth,
  area,
  schooling,
  school,
  grade,
  homeLanguages,
  gender,
  avatar,
  review,
}

/// Why the current answer can't be accepted yet. The UI words each one kindly.
enum StepIssue {
  termsRequired,
  guardianNameRequired,
  relationshipRequired,
  childNameRequired,
  dateOfBirthRequired,
  ageOutsideRange,
  choiceRequired,
  schoolRequired,
  languagesRequired,
}

enum SubmitStatus { idle, submitting, failed }

/// Maps the server's 422 messages to the question they are about. Errors on the
/// body as a whole (the backend's model-level checks name no field) are placed by
/// their wording; anything unplaced goes to the review screen.
Map<OnboardingStep, List<FieldError>> mapFieldErrors(
  List<FieldError> errors, {
  required Set<OnboardingStep> available,
}) {
  OnboardingStep stepFor(FieldError e) {
    final field = e.path.isEmpty ? null : e.path.first;
    final byField = switch (field) {
      'consent' => OnboardingStep.consent,
      'guardian_name' || 'guardian_relationship' => OnboardingStep.guardian,
      'child_name' => OnboardingStep.childName,
      'date_of_birth' => OnboardingStep.dateOfBirth,
      'area' => OnboardingStep.area,
      'schooling' => OnboardingStep.schooling,
      'school_id' || 'school_name' => OnboardingStep.school,
      'grade' => OnboardingStep.grade,
      'home_languages' => OnboardingStep.homeLanguages,
      'gender' => OnboardingStep.gender,
      'avatar' => OnboardingStep.avatar,
      _ => null,
    };
    if (byField != null) return byField;
    final m = e.message.toLowerCase();
    if (m.contains('date of birth')) return OnboardingStep.dateOfBirth;
    if (m.contains('school')) return OnboardingStep.school;
    if (m.contains('consent')) return OnboardingStep.consent;
    if (m.contains('home language')) return OnboardingStep.homeLanguages;
    return OnboardingStep.review;
  }

  final result = <OnboardingStep, List<FieldError>>{};
  for (final e in errors) {
    var step = stepFor(e);
    if (!available.contains(step)) step = OnboardingStep.review;
    (result[step] ??= []).add(
      FieldError(e.path, _plain(e.message), type: e.type),
    );
  }
  return result;
}

/// Pydantic prefixes its custom errors with "Value error, ".
String _plain(String message) => message.startsWith('Value error, ')
    ? message.substring('Value error, '.length)
    : message;

/// One onboarding run: the first child (with the guardian question) or a sibling
/// (without it, when this device already knows the guardian's answers).
///
/// Every change is saved as a draft, so the flow survives the app being closed.
class OnboardingController extends ChangeNotifier {
  OnboardingController({
    required this.api,
    required this.store,
    required this.userId,
    required this.phone,
    required this.forSibling,
    this.knownGuardian,
    DateTime Function()? today,
  }) : _today = today ?? DateTime.now;

  final ApiClient api;
  final OnboardingStore store;
  final String userId;

  /// The signed-in phone: the guardian phone, never asked again.
  final String phone;
  final bool forSibling;

  /// When set, the guardian question is skipped and these answers are sent.
  final KnownGuardian? knownGuardian;
  final DateTime Function() _today;

  OnboardingAnswers answers = OnboardingAnswers();
  OnboardingStep _step = OnboardingStep.consent;
  Map<OnboardingStep, List<FieldError>> serverErrors = {};
  StepIssue? shownIssue;
  SubmitStatus submitStatus = SubmitStatus.idle;
  ApiErrorKind? submitError;
  OnboardingOptions? options;
  bool optionsFailed = false;
  bool restoredFromDraft = false;
  bool _guardianNameEdited = false;
  bool _guardianRelationshipEdited = false;
  bool _disposed = false;

  OnboardingStep get step => _step;

  List<OnboardingStep> get steps => [
    OnboardingStep.consent,
    if (knownGuardian == null) OnboardingStep.guardian,
    OnboardingStep.childName,
    OnboardingStep.dateOfBirth,
    OnboardingStep.area,
    OnboardingStep.schooling,
    if (answers.attendsSchool) ...[OnboardingStep.school, OnboardingStep.grade],
    OnboardingStep.homeLanguages,
    OnboardingStep.gender,
    OnboardingStep.avatar,
    OnboardingStep.review,
  ];

  int get index => steps.indexOf(_step);
  bool get isFirst => index == 0;
  bool get isOptional =>
      _step == OnboardingStep.gender || _step == OnboardingStep.avatar;

  /// Restores a saved draft for this user and kind of run, and loads the options.
  Future<void> load() async {
    final draft = await store.readDraft(userId);
    if (draft != null && draft.forSibling == forSibling) {
      answers = draft.answers;
      restoredFromDraft = true;
      final saved = OnboardingStep.values.where(
        (s) => s.name == draft.stepName,
      );
      if (saved.isNotEmpty && steps.contains(saved.first)) {
        _step = saved.first;
      }
    }
    notifyListeners();
    await loadOptions();
  }

  /// Clears any saved draft for this user and restarts the onboarding flow cleanly.
  Future<void> discardDraft() async {
    await store.clearDraft();
    if (_disposed) return;
    answers = OnboardingAnswers();
    _step = OnboardingStep.consent;
    serverErrors = {};
    shownIssue = null;
    submitStatus = SubmitStatus.idle;
    submitError = null;
    restoredFromDraft = false;
    _guardianNameEdited = false;
    _guardianRelationshipEdited = false;
    notifyListeners();
    if (forSibling) unawaited(prefillGuardian());
  }

  Future<void> loadOptions() async {
    try {
      options = await api.onboardingOptions();
      optionsFailed = false;
    } on ApiException {
      optionsFailed = true;
    }
    notifyListeners();
  }

  /// Fills empty guardian fields after the draft is loaded.
  Future<void> prefillGuardian() async {
    try {
      final profile = await api.guardianProfile();
      if (_disposed ||
          profile == null ||
          submitStatus == SubmitStatus.submitting) {
        return;
      }
      if (!_guardianNameEdited && answers.guardianName.isEmpty) {
        answers.guardianName = profile.name;
      }
      if (!_guardianRelationshipEdited &&
          answers.guardianRelationship == null) {
        answers.guardianRelationship = profile.relationship;
      }
      notifyListeners();
    } on ApiException {
      // Onboarding can proceed with manual answers.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Changes an answer and saves the draft.
  void update(void Function(OnboardingAnswers a) change) {
    final name = answers.guardianName;
    final relationship = answers.guardianRelationship;
    change(answers);
    _guardianNameEdited |= name != answers.guardianName;
    _guardianRelationshipEdited |= relationship != answers.guardianRelationship;
    shownIssue = null;
    serverErrors.remove(_step);
    if (_step == OnboardingStep.schooling) {
      serverErrors.remove(OnboardingStep.school);
    }
    notifyListeners();
    _save();
  }

  /// What's missing on [step], if anything.
  StepIssue? issueFor(OnboardingStep step) {
    final a = answers;
    switch (step) {
      case OnboardingStep.consent:
        return a.consentTerms ? null : StepIssue.termsRequired;
      case OnboardingStep.guardian:
        if (a.guardianName.trim().isEmpty) {
          return StepIssue.guardianNameRequired;
        }
        return a.guardianRelationship == null
            ? StepIssue.relationshipRequired
            : null;
      case OnboardingStep.childName:
        return a.childName.trim().isEmpty ? StepIssue.childNameRequired : null;
      case OnboardingStep.dateOfBirth:
        final dob = a.dateOfBirth;
        if (dob == null) return StepIssue.dateOfBirthRequired;
        return isSupportedAge(dob, _today()) ? null : StepIssue.ageOutsideRange;
      case OnboardingStep.area:
        return a.area == null ? StepIssue.choiceRequired : null;
      case OnboardingStep.schooling:
        return a.schooling == null ? StepIssue.choiceRequired : null;
      case OnboardingStep.school:
        final ok = a.schoolIsNew
            ? a.schoolName.trim().isNotEmpty
            : a.schoolId != null;
        return ok ? null : StepIssue.schoolRequired;
      case OnboardingStep.grade:
        return a.grade == null ? StepIssue.choiceRequired : null;
      case OnboardingStep.homeLanguages:
        return a.homeLanguages.isEmpty ? StepIssue.languagesRequired : null;
      case OnboardingStep.gender:
      case OnboardingStep.avatar:
      case OnboardingStep.review:
        return null;
    }
  }

  /// Moves on if the current answer is complete; otherwise shows what's missing.
  bool next() {
    final issue = issueFor(_step);
    if (issue != null) {
      shownIssue = issue;
      notifyListeners();
      return false;
    }
    _goTo(index + 1);
    return true;
  }

  /// Optional questions only: clears the answer and moves on.
  void skip() {
    if (!isOptional) return;
    update((a) {
      if (_step == OnboardingStep.gender) a.gender = null;
      if (_step == OnboardingStep.avatar) a.avatar = null;
    });
    _goTo(index + 1);
  }

  /// Returns false on the first question (the caller leaves the flow).
  bool back() {
    if (isFirst) return false;
    _goTo(index - 1);
    return true;
  }

  void goTo(OnboardingStep step) {
    if (steps.contains(step)) _goTo(steps.indexOf(step));
  }

  void _goTo(int i) {
    final all = steps;
    _step = all[i.clamp(0, all.length - 1)];
    shownIssue = null;
    notifyListeners();
    _save();
  }

  void _save() => store.writeDraft(
    OnboardingDraft(
      userId: userId,
      forSibling: forSibling,
      stepName: _step.name,
      answers: answers,
    ),
  );

  /// Sends the answers. On success the draft is cleared and the guardian's answers
  /// are remembered for adding a sibling. On a 422 the messages are placed next to
  /// their questions and the flow jumps to the first one.
  Future<OnboardingResult?> submit({required String locale}) async {
    if (submitStatus == SubmitStatus.submitting) return null;
    final firstIncomplete = steps.where((s) => issueFor(s) != null);
    if (firstIncomplete.isNotEmpty) {
      goTo(firstIncomplete.first);
      shownIssue = issueFor(firstIncomplete.first);
      notifyListeners();
      return null;
    }
    final guardian = knownGuardian;
    if (guardian != null) {
      answers
        ..guardianName = guardian.name
        ..guardianRelationship = guardian.relationship;
    }
    submitStatus = SubmitStatus.submitting;
    submitError = null;
    serverErrors = {};
    notifyListeners();
    try {
      final result = await api.onboard(
        answers.toRequest(guardianPhone: phone, locale: locale),
      );
      await store.clearDraft();
      await store.writeGuardian(
        KnownGuardian(
          userId: userId,
          name: answers.guardianName.trim(),
          relationship: answers.guardianRelationship!,
        ),
      );
      submitStatus = SubmitStatus.idle;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      submitStatus = SubmitStatus.failed;
      submitError = e.kind;
      if (e.kind == ApiErrorKind.validation) {
        serverErrors = mapFieldErrors(e.fieldErrors, available: steps.toSet());
        final firstWithError = steps.where(serverErrors.containsKey);
        if (firstWithError.isNotEmpty) {
          _goTo(steps.indexOf(firstWithError.first));
        }
      }
      notifyListeners();
      return null;
    }
  }
}
