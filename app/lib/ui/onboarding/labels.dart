import '../../api/api_client.dart';
import '../../l10n/gen/app_localizations.dart';

String? translatedOnboardingError(AppLocalizations l10n, FieldError error) =>
    switch ((error.path.firstOrNull, error.type)) {
      ('date_of_birth', 'age_out_of_range') => l10n.onbDobOutOfRange,
      ('date_of_birth', 'date_of_birth_in_future') => l10n.onbDobOutOfRange,
      ('school_name', 'school_required') => l10n.onbSchoolRequired,
      ('school_id', 'school_not_found') => l10n.onbSchoolNotFound,
      _ => null,
    };

/// Labels for the option keys `GET /onboarding/options` returns. A key the app
/// doesn't know yet (the lists can grow without an app release, D7) shows as the
/// key itself rather than breaking the screen.
extension OptionLabels on AppLocalizations {
  String relationship(String key) => switch (key) {
    'mother' => relMother,
    'father' => relFather,
    'guardian' => relGuardian,
    'teacher' => relTeacher,
    _ => key,
  };

  String area(String key) => switch (key) {
    'karachi' => areaKarachi,
    'lahore' => areaLahore,
    'islamabad' => areaIslamabad,
    'rawalpindi' => areaRawalpindi,
    'faisalabad' => areaFaisalabad,
    'multan' => areaMultan,
    'peshawar' => areaPeshawar,
    'quetta' => areaQuetta,
    'other' => areaOther,
    _ => key,
  };

  String grade(String key) => switch (key) {
    'playgroup' => gradePlaygroup,
    'nursery' => gradeNursery,
    'prep' => gradePrep,
    _ => int.tryParse(key) != null ? gradeClass(key) : key,
  };

  String language(String key) => switch (key) {
    'urdu' => langUrdu,
    'english' => langEnglish,
    'punjabi' => langPunjabi,
    'pashto' => langPashto,
    'sindhi' => langSindhi,
    'other' => langOther,
    _ => key,
  };

  String gender(String key) => switch (key) {
    'male' => genderMale,
    'female' => genderFemale,
    'other' => genderOther,
    'prefer_not_to_say' => genderPreferNot,
    _ => key,
  };

  String avatar(String key) => switch (key) {
    'fox' => avatarFox,
    'owl' => avatarOwl,
    'panda' => avatarPanda,
    'robot' => avatarRobot,
    'star' => avatarStar,
    _ => key,
  };

  String schooling(String key) => switch (key) {
    'school' => schoolingSchool,
    'home_school' => schoolingHome,
    _ => key,
  };

  /// `8_10` → "Age 8 to 10".
  String ageBandLabel(String band) {
    final parts = band.split('_');
    return parts.length == 2 ? ageBand(parts[0], parts[1]) : band;
  }
}
