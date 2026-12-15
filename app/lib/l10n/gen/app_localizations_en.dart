// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String adminWelcome(String name) {
    return 'Welcome, $name';
  }

  @override
  String get adminDirectory => 'Staff directory';

  @override
  String get adminCreate => 'Create staff account';

  @override
  String get adminReviews => 'Review workspace';

  @override
  String get adminOverview => 'Staff overview';

  @override
  String get adminTotal => 'Total staff';

  @override
  String get adminActiveStaff => 'Active staff';

  @override
  String get adminTeachers => 'Teachers';

  @override
  String get adminTherapists => 'Therapists';

  @override
  String get adminInactiveStaff => 'Deactivated staff';

  @override
  String get adminSearch => 'Search by name or phone';

  @override
  String get adminRole => 'Role';

  @override
  String get adminStatus => 'Account status';

  @override
  String get adminAllRoles => 'All roles';

  @override
  String get adminAllStatuses => 'All statuses';

  @override
  String get adminActive => 'Active';

  @override
  String get adminInactive => 'Deactivated';

  @override
  String get adminNoStaff => 'No staff match your search or filters.';

  @override
  String get adminDirectoryEmpty => 'No staff accounts to display.';

  @override
  String get adminClearFilters => 'Clear filters';

  @override
  String adminPageRange(int first, int last, int total) {
    return '$first–$last of $total';
  }

  @override
  String get adminPrevious => 'Previous page';

  @override
  String get adminNext => 'Next page';

  @override
  String get adminStaffMember => 'Staff member';

  @override
  String get adminActions => 'Actions';

  @override
  String get adminDetails => 'Account details';

  @override
  String get adminDeactivate => 'Deactivate';

  @override
  String get adminName => 'Full name';

  @override
  String get adminNameRequired => 'Enter the staff member’s full name.';

  @override
  String get adminRoleRequired => 'Choose a staff role.';

  @override
  String get adminSelectRole => 'Choose a role';

  @override
  String get adminCreated => 'Staff account created.';

  @override
  String get adminDuplicate => 'An account already uses this mobile number.';

  @override
  String get adminInvalid => 'Check the details and try again.';

  @override
  String get adminRestricted =>
      'You need an active admin account to open this page.';

  @override
  String get adminMissing => 'This staff account could not be found.';

  @override
  String get adminCannotDeactivate =>
      'This account cannot be deactivated. Your own account and the last active admin are protected.';

  @override
  String get adminCreatedAt => 'Created on';

  @override
  String get adminDeactivatedAt => 'Deactivated on';

  @override
  String get adminDeactivatedBy => 'Deactivated by (admin ID)';

  @override
  String get adminDeactivateReason => 'Reason for deactivation';

  @override
  String get adminDeactivateTitle => 'Deactivate account?';

  @override
  String get adminSessionWarning =>
      'All active sessions for this person will end immediately. They will no longer be able to sign in.';

  @override
  String get adminReasonRequired =>
      'Write a reason to deactivate this account.';

  @override
  String get adminConfirmDeactivate => 'Confirm deactivation';

  @override
  String get adminDeactivated => 'Staff account deactivated.';

  @override
  String get adminNoQueues => 'No review queues available';

  @override
  String get adminReviewApproval => 'Approved queues will appear here.';

  @override
  String get adminQueueUpdate =>
      'Update Safar to open the available review queues.';

  @override
  String get loginPhoneLabel => 'Mobile number';

  @override
  String get loginCodeLabel => 'Check your messages';

  @override
  String get loginCodeField => '6-digit code';

  @override
  String get loginSending => 'Sending code…';

  @override
  String get loginChecking => 'Checking code…';

  @override
  String get loginResend => 'Resend code';

  @override
  String get loginResent => 'A new code was sent. Use the latest code.';

  @override
  String get onbSaving => 'Saving answers…';

  @override
  String get gameComplete => 'Activity finished';

  @override
  String get gameStopped => 'Activity stopped';

  @override
  String get gamePaused => 'Game paused';

  @override
  String get gamePause => 'Pause';

  @override
  String get wordReplay => 'Play word again';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get comfortTitle => 'Comfort & accessibility';

  @override
  String get comfortCalmMode => 'Calm colors';

  @override
  String get comfortCalmModeHelp =>
      'Use softer, lower-contrast card backgrounds.';

  @override
  String get comfortReducedMotion => 'Reduce motion';

  @override
  String get comfortReducedMotionHelp =>
      'Turn off screen animations and transitions.';

  @override
  String get comfortLargeText => 'Larger text';

  @override
  String get comfortLargeTextHelp => 'Increase text size across screens.';

  @override
  String get comfortSound => 'Sound on';

  @override
  String get comfortSoundHelp =>
      'Play spoken word prompts during listening activities.';

  @override
  String get comfortSoundMutedNotice =>
      'Sound is turned off in Settings. Turn sound on to hear the word.';

  @override
  String get comfortTurnSoundOn => 'Turn sound on';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncSending => 'Syncing saved activity…';

  @override
  String get syncClear => 'Nothing is waiting to sync on this device.';

  @override
  String get syncHeld =>
      'Some activity could not be sent. It is still on this device.';

  @override
  String get syncPending =>
      'Activity is saved on this device and waiting to sync.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncUnavailable =>
      'Safar couldn’t sync. Your activity is still on this device.';

  @override
  String get syncStateSynced => 'Synced';

  @override
  String get syncStateSaved => 'Saved on device';

  @override
  String get syncStateWaiting => 'Waiting to sync';

  @override
  String get syncStateSending => 'Sending…';

  @override
  String get syncStateFailed => 'Sync failed';

  @override
  String get syncStateHeld => 'Held back';

  @override
  String syncPendingCount(int count) {
    return '$count saved items waiting to sync.';
  }

  @override
  String get syncAllDone => 'All saved results have synced.';

  @override
  String get reconnectAction => 'Reconnect';

  @override
  String get reconnectAndSync => 'Reconnect and sync';

  @override
  String get reconnectAndSave => 'Reconnect and save';

  @override
  String get reconnectAndStart => 'Reconnect and start';

  @override
  String get offlineSetupSaved =>
      'Your answers are saved on this device. Connect to the internet to finish setup.';

  @override
  String get offlineStartNeeded =>
      'Starting a new activity needs an internet connection. Your saved progress is safe.';

  @override
  String get offlineResumeTitle => 'Saved activity on this device';

  @override
  String offlineResumeBody(String activity) {
    return 'You can continue $activity offline. Results will sync when you reconnect.';
  }

  @override
  String get offlineResumeButton => 'Continue saved activity';

  @override
  String get todayStartFresh => 'Start over';

  @override
  String get loadingLabel => 'Loading…';

  @override
  String get todayNext => 'Up next';

  @override
  String get todayStartConflict =>
      'This start request conflicts with an earlier one. Ask a guardian for help.';

  @override
  String get todayPlan => 'Practice plan';

  @override
  String get pondInstructions =>
      'Tap when you see a fish. If you see a leaf, wait quietly for the next picture.';

  @override
  String get pondFish => 'Fish';

  @override
  String get pondLeaf => 'Leaf';

  @override
  String get wordInstructions =>
      'Listen to a word in English, then tap the picture that matches it.';

  @override
  String get wordListen => 'Listen';

  @override
  String get wordAudioError =>
      'The word could not play. Tap Listen to try again.';

  @override
  String get wordCat => 'Cat';

  @override
  String get wordBat => 'Bat';

  @override
  String get wordCoat => 'Coat';

  @override
  String get wordGoat => 'Goat';

  @override
  String get wordBear => 'Bear';

  @override
  String get wordPear => 'Pear';

  @override
  String get wordChair => 'Chair';

  @override
  String get wordHair => 'Hair';

  @override
  String get wordLight => 'Light';

  @override
  String get wordKite => 'Kite';

  @override
  String get viewProgress => 'View progress';

  @override
  String get week1ProgressTitle => 'Week 1 progress';

  @override
  String get week1NoDays => 'No days completed yet.';

  @override
  String week1Day(int day) {
    return 'Day $day';
  }

  @override
  String get week1Complete => 'Complete';

  @override
  String get week1NotComplete => 'Not completed yet';

  @override
  String get progressNextTitle => 'Next step';

  @override
  String progressNextWeek1(int day) {
    return 'Continue Week 1 with Day $day.';
  }

  @override
  String get progressNextPlan =>
      'Week 1 is complete. Practice plan activities are ready.';

  @override
  String progressNextRecheck(int sequence, int remaining) {
    return 'Check-in $sequence is due. $remaining activities left.';
  }

  @override
  String get progressOpenToday => 'Open Today';

  @override
  String progressDaysSummary(int completed, int total) {
    return '$completed of $total days completed';
  }

  @override
  String get progressFinishedActivities => 'Finished or skipped';

  @override
  String get progressSuggestedGames => 'Suggested games';

  @override
  String get progressNoGames => 'No games are ready to play right now.';

  @override
  String get progressUpcomingActivities => 'Other activities in the schedule';

  @override
  String get progressCurrentActivities => 'Current activities';

  @override
  String get progressOptionalPractice => 'Optional practice';

  @override
  String get progressPracticeAreas => 'Practice areas';

  @override
  String get progressPlanTitle => 'Practice plan';

  @override
  String get progressPlanLocked =>
      'Your child\'s practice plan unlocks after all 7 Week 1 days are complete.';

  @override
  String get progressPlanEmpty =>
      'No practice areas are listed in this plan yet.';

  @override
  String get progressPlanUnavailable =>
      'Practice plan details aren\'t available right now.';

  @override
  String get progressScheduleUnavailable =>
      'Today\'s activities aren\'t available right now.';

  @override
  String get progressRecheckTitle => '6-week check-in';

  @override
  String progressRecheckCount(int done, int remaining) {
    return '$done done, $remaining remaining';
  }

  @override
  String get progressLoading => 'Loading progress and plan…';

  @override
  String get todayLoading => 'Loading today\'s activities…';

  @override
  String todayNextWeek1(int day) {
    return 'Finish today\'s activities to complete Day $day.';
  }

  @override
  String get todayNextPlan => 'Pick any practice activity below.';

  @override
  String get todayNextRecheck =>
      'Complete the check-in activities below to update the practice plan.';

  @override
  String get moduleFocusAttention => 'Focus & attention';

  @override
  String get moduleSpeechLanguage => 'Speech & language';

  @override
  String get moduleSocialEmotional => 'Social & feelings';

  @override
  String get moduleConfidenceBuilder => 'Confidence builder';

  @override
  String get moduleRoutineSensory => 'Routine & comfort';

  @override
  String get onbSchoolNotFound =>
      'That school is no longer available. Choose another or enter its name.';

  @override
  String get todayTitle => 'Today';

  @override
  String todayDayOfTotal(int day, int total) {
    return 'Day $day of $total';
  }

  @override
  String get todayRecheck => 'Check-in activities';

  @override
  String get todayNoActivities => 'There are no activities to play right now.';

  @override
  String get todayReoffers => 'Try again if you like';

  @override
  String get todayPlaceholder => 'This activity is coming soon.';

  @override
  String get todayPlay => 'Play';

  @override
  String get todayContinue => 'Continue';

  @override
  String get todayContinueActivity => 'Continue activity';

  @override
  String get todaySkip => 'Skip for now';

  @override
  String get todayFinish => 'Finish session';

  @override
  String get todaySaved => 'Saved on this device. Waiting to sync.';

  @override
  String get todayMoodBefore => 'How do you feel before playing?';

  @override
  String get todayMoodAfter => 'How do you feel after playing?';

  @override
  String get todayMoodSkip => 'Skip check-in';

  @override
  String get moodVeryLow => 'Very low';

  @override
  String get moodLow => 'Low';

  @override
  String get moodOkay => 'Okay';

  @override
  String get moodGood => 'Good';

  @override
  String get moodVeryGood => 'Very good';

  @override
  String get starsTitle => 'Stars, not clouds';

  @override
  String get starsInstructions => 'Tap the star. Wait when you see a cloud.';

  @override
  String get starsReady => 'Start game';

  @override
  String get starsStop => 'Stop for now';

  @override
  String get starsEffort => 'Thanks for giving it a try!';

  @override
  String get starsStar => 'Star';

  @override
  String get starsCloud => 'Cloud';

  @override
  String get starsWait => 'Get ready';

  @override
  String get starsStorageError =>
      'The response could not be saved. Try saving it again.';

  @override
  String get todayDone => 'Done for now';

  @override
  String get todayBack => 'Back to activities';

  @override
  String get activitySensory => 'Comfort settings';

  @override
  String get activityWhichWord => 'Which word?';

  @override
  String get activityPond => 'Watch the pond';

  @override
  String get activityFollow => 'Follow the instructions';

  @override
  String get activityCopy => 'Copy the pattern';

  @override
  String get activityStory => 'Story and questions';

  @override
  String get activityRead => 'Read and answer';

  @override
  String get activitySpeak => 'Say this line';

  @override
  String get activityPicture => 'Name the picture';

  @override
  String get activityRetell => 'Retell the story';

  @override
  String get activityFeel => 'How do they feel?';

  @override
  String get activityWhat => 'What would you do?';

  @override
  String get activityOops => 'Try again';

  @override
  String get activityLevel => 'Choose a level';

  @override
  String get activityAbout => 'About me';

  @override
  String get appTitle => 'Safar';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUrdu => 'اردو';

  @override
  String get languageRomanUrdu => 'Roman Urdu';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get loginPhonePrompt => 'Your phone number';

  @override
  String get loginPhoneInvalid =>
      'Please enter a Pakistani mobile number, like 0300 1234567.';

  @override
  String get loginSendCode => 'Send me a code';

  @override
  String loginCodePrompt(String phone) {
    return 'Enter the 6-digit code we sent to $phone';
  }

  @override
  String get loginCodeInvalid => 'The code has 6 digits.';

  @override
  String get loginVerify => 'Sign in';

  @override
  String get loginChangeNumber => 'Use a different number';

  @override
  String get loginWrongCode =>
      'That code didn\'t work. Please check it and try again.';

  @override
  String get loginTooManyRequests =>
      'Too many codes were asked for. Please wait a few minutes and try again.';

  @override
  String loginDevCode(String code) {
    return 'Development code: $code';
  }

  @override
  String get errorNoConnection =>
      'Can\'t reach Safar right now. Please check the internet and try again.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get homeSignedIn => 'You are signed in.';

  @override
  String get signOut => 'Sign out';

  @override
  String get debugQueueTitle => 'Event queue (debug)';

  @override
  String debugQueuePending(int count) {
    return 'Waiting to send: $count';
  }

  @override
  String debugQueueParked(int count) {
    return 'Held back (server refused): $count';
  }

  @override
  String debugLastSync(String result) {
    return 'Last sync: $result';
  }

  @override
  String get debugNever => 'never';

  @override
  String get debugSyncNow => 'Sync now';

  @override
  String get debugChildId => 'Child ID';

  @override
  String get debugAddTestEvents => 'Add 3 test events';

  @override
  String get debugOpenQueue => 'Event queue';

  @override
  String onbProgress(int current, int total) {
    return 'Question $current of $total';
  }

  @override
  String get onbBack => 'Back';

  @override
  String get onbNext => 'Next';

  @override
  String get onbSkip => 'Skip';

  @override
  String get onbSubmit => 'Save and finish';

  @override
  String get onbAddChildTitle => 'Add a child';

  @override
  String get onbOptionsFailed =>
      'Can\'t load the choices right now. Please check the internet.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get onbChoiceRequired => 'Please choose one.';

  @override
  String get onbConsentTitle => 'Before we start';

  @override
  String get onbConsentIntro =>
      'Safar uses your answers to choose activities for your child. You can review these choices before you save.';

  @override
  String get onbConsentTerms =>
      'I agree to Safar\'s terms of use and privacy notice';

  @override
  String get onbConsentTermsHelp =>
      'Required. Your child\'s information is kept private and is never shared without your permission.';

  @override
  String get onbConsentAudio => 'Voice recordings';

  @override
  String get onbConsentAudioHelp =>
      'Some activities ask your child to speak. Can Safar keep these recordings? If you say no, your child can still play everything else.';

  @override
  String get onbConsentVideo => 'Video';

  @override
  String get onbConsentVideoHelp =>
      'Can Safar keep short videos from activities that use the camera? You can say no.';

  @override
  String get onbConsentTeacher => 'Share with a teacher';

  @override
  String get onbConsentTeacherHelp =>
      'Let a teacher you invite see how your child is doing. You choose the teacher later.';

  @override
  String get onbConsentTermsRequired =>
      'To continue, please agree to the terms.';

  @override
  String get onbGuardianTitle => 'About you';

  @override
  String get onbGuardianName => 'Your name';

  @override
  String get onbGuardianRelationship => 'You are the child\'s';

  @override
  String get onbGuardianNameRequired => 'Please write your name.';

  @override
  String get relMother => 'Mother';

  @override
  String get relFather => 'Father';

  @override
  String get relGuardian => 'Guardian';

  @override
  String get relTeacher => 'Teacher';

  @override
  String get onbChildNameTitle => 'What is your child\'s name or nickname?';

  @override
  String get onbChildNameRequired => 'Please write a name or nickname.';

  @override
  String get onbDobTitle => 'When was your child born?';

  @override
  String get onbDobHelp => 'Safar is made for children aged 5 to 12.';

  @override
  String get onbDobPick => 'Choose the date';

  @override
  String get onbDobChange => 'Change the date';

  @override
  String get onbDobRequired => 'Please choose the date of birth.';

  @override
  String get onbDobOutOfRange =>
      'Safar is made for children aged 5 to 12, so this date can\'t be used. Please check it.';

  @override
  String get onbAreaTitle => 'Where do you live?';

  @override
  String get areaKarachi => 'Karachi';

  @override
  String get areaLahore => 'Lahore';

  @override
  String get areaIslamabad => 'Islamabad';

  @override
  String get areaRawalpindi => 'Rawalpindi';

  @override
  String get areaFaisalabad => 'Faisalabad';

  @override
  String get areaMultan => 'Multan';

  @override
  String get areaPeshawar => 'Peshawar';

  @override
  String get areaQuetta => 'Quetta';

  @override
  String get areaOther => 'Somewhere else';

  @override
  String get onbSchoolingTitle => 'Does your child go to school?';

  @override
  String get schoolingSchool => 'Yes, to a school';

  @override
  String get schoolingHome => 'No, learns at home';

  @override
  String get onbSchoolTitle => 'Which school?';

  @override
  String get onbSchoolSearch => 'Search by school name';

  @override
  String get onbSchoolNoResults => 'No school found with that name.';

  @override
  String get onbSchoolNotListed => 'My child\'s school isn\'t in the list';

  @override
  String get onbSchoolBackToSearch => 'Search the list instead';

  @override
  String get onbSchoolNewName => 'School name';

  @override
  String get onbSchoolRequired => 'Please pick the school, or write its name.';

  @override
  String get onbGradeTitle => 'Which class is your child in?';

  @override
  String get gradePlaygroup => 'Playgroup';

  @override
  String get gradeNursery => 'Nursery';

  @override
  String get gradePrep => 'Prep';

  @override
  String gradeClass(String number) {
    return 'Class $number';
  }

  @override
  String get onbLanguagesTitle => 'Which languages do you speak at home?';

  @override
  String get onbLanguagesHelp => 'Choose all that apply.';

  @override
  String get onbLanguagesRequired => 'Please choose at least one.';

  @override
  String get langUrdu => 'Urdu';

  @override
  String get langEnglish => 'English';

  @override
  String get langPunjabi => 'Punjabi';

  @override
  String get langPashto => 'Pashto';

  @override
  String get langSindhi => 'Sindhi';

  @override
  String get langOther => 'Another language';

  @override
  String get onbGenderTitle => 'Your child is a';

  @override
  String get onbOptionalHelp => 'You can skip this question.';

  @override
  String get genderMale => 'Boy';

  @override
  String get genderFemale => 'Girl';

  @override
  String get genderOther => 'Other';

  @override
  String get genderPreferNot => 'Prefer not to say';

  @override
  String get onbAvatarTitle => 'Pick a picture for your child';

  @override
  String get onbAvatarHelp => 'Your child can choose or change it later.';

  @override
  String get avatarFox => 'Fox';

  @override
  String get avatarOwl => 'Owl';

  @override
  String get avatarPanda => 'Panda';

  @override
  String get avatarRobot => 'Robot';

  @override
  String get avatarStar => 'Star';

  @override
  String get onbReviewTitle => 'Check your answers';

  @override
  String get onbReviewEdit => 'Change';

  @override
  String get onbReviewPhone => 'Your phone';

  @override
  String get onbReviewConsent => 'Permissions';

  @override
  String get onbReviewGuardian => 'You';

  @override
  String get onbReviewChild => 'Child';

  @override
  String get onbReviewDob => 'Date of birth';

  @override
  String get onbReviewArea => 'Area';

  @override
  String get onbReviewSchooling => 'School';

  @override
  String get onbReviewGrade => 'Class';

  @override
  String get onbReviewLanguages => 'Home languages';

  @override
  String get onbReviewGender => 'Gender';

  @override
  String get onbReviewAvatar => 'Picture';

  @override
  String get onbNotGiven => 'Not given';

  @override
  String get onbYes => 'Yes';

  @override
  String get onbNo => 'No';

  @override
  String onbConsentSummary(
    String terms,
    String audio,
    String video,
    String teacher,
  ) {
    return 'Terms: $terms. Voice: $audio. Video: $video. Teacher: $teacher.';
  }

  @override
  String get onbSubmitNeedsLook => 'Some answers need another look.';

  @override
  String get pickerTitle => 'Who is playing?';

  @override
  String get pickerAddChild => 'Add a child';

  @override
  String get pickerResumeChild => 'Resume adding a child';

  @override
  String get onbDraftRestored => 'Resumed your saved setup draft.';

  @override
  String get onbDiscardDraft => 'Start fresh';

  @override
  String get onbReloadOptions => 'Reload options';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get editProfileButton => 'Edit profile';

  @override
  String get editProfileSave => 'Save changes';

  @override
  String get editProfileSaved => 'Profile updated.';

  @override
  String get editConsentSection => 'Update permissions';

  @override
  String get editConsentHelp =>
      'Turn on only if you want to record a new set of permissions.';

  @override
  String get accessChangedError =>
      'Your access to this child has changed. Return to the child list to refresh.';

  @override
  String get accessRoleError =>
      'This account can\'t open the child list. Sign out or check your account role.';

  @override
  String get returnToChildren => 'Back to child list';

  @override
  String ageBand(String from, String to) {
    return 'Age $from to $to';
  }

  @override
  String homePlaying(String name) {
    return '$name is playing';
  }

  @override
  String get homeChangeChild => 'Change child';

  @override
  String get dashboardRoleUnavailable =>
      'We couldn’t confirm your account. Connect and try again.';

  @override
  String get dashboardTeacher => 'Teacher';

  @override
  String get dashboardTherapist => 'Therapist';

  @override
  String get dashboardAdmin => 'Admin';

  @override
  String get dashboardAdminLanding =>
      'You’re signed in to Safar as an administrator.';

  @override
  String get dashboardAccessChanged =>
      'Access has changed. Refresh to see what is available.';

  @override
  String get dashboardNoChildren => 'No children are shared with you yet.';

  @override
  String get dashboardRefresh => 'Refresh';

  @override
  String get dashboardLastOpened => 'Last opened';

  @override
  String get dashboardAssignments => 'Assigned practice';

  @override
  String get dashboardReview => 'Practice review';

  @override
  String get dashboardAssign => 'Assign a game';

  @override
  String get dashboardNoAssignments => 'No games assigned yet.';

  @override
  String get dashboardAssigned => 'Ready to play';

  @override
  String get dashboardGame => 'Game';

  @override
  String get dashboardDueDate => 'Due';

  @override
  String get dashboardDueOptional => 'Add a due date (optional)';

  @override
  String get dashboardClearDate => 'Clear date';

  @override
  String get dashboardCancel => 'Cancel';

  @override
  String get dashboardBaseline => 'Starting point';

  @override
  String get dashboardLatestRecheck => 'Latest check-in';

  @override
  String get dashboardNoScores => 'No scores are available for this check-in.';

  @override
  String get dashboardNoRecheck =>
      'There hasn’t been a follow-up check-in yet.';

  @override
  String get dashboardOverride => 'Update practice plan';

  @override
  String get dashboardPlanHistory => 'Plan history';

  @override
  String dashboardPlanVersion(int version) {
    return 'Version $version';
  }

  @override
  String get dashboardWeightsHint =>
      'Enter a share for each area you want to include. The percentages must add up to 100.';

  @override
  String get dashboardReason => 'Reason for the change';

  @override
  String get dashboardReasonRequired => 'Write a reason before saving.';

  @override
  String get dashboardSave => 'Save';

  @override
  String get dashboardSharing => 'Sharing';

  @override
  String get dashboardGrant => 'Share access';

  @override
  String get dashboardNoShares => 'No staff access has been shared yet.';

  @override
  String get dashboardRevoke => 'Remove access';

  @override
  String get dashboardRevokeConfirm =>
      'Remove this person’s access to this child?';

  @override
  String get dashboardRestoreConfirm =>
      'Give this person access to this child again?';

  @override
  String get dashboardRevoked => 'Access removed';

  @override
  String get dashboardAccessOn => 'Access active';

  @override
  String get dashboardAccessPaused => 'Access unavailable';

  @override
  String get dashboardStaffPhone => 'Staff member’s registered phone';

  @override
  String get dashboardStaffNotFound =>
      'No active account matches that number and role.';

  @override
  String get dashboardTeacherConsentOff =>
      'Turn on teacher sharing in the child’s consent settings first.';

  @override
  String get dashboardSharingConsent => 'Edit consent settings';

  @override
  String get dashboardPlayNext => 'Play next';

  @override
  String get dashboardRecent => 'Recent activities';

  @override
  String get dashboardNoRecent => 'No completed activities to show yet.';

  @override
  String get skillAttention => 'Staying focused';

  @override
  String get skillPause => 'Pausing and waiting';

  @override
  String get skillRemember => 'Remembering steps';

  @override
  String get skillListen => 'Listening to understand';

  @override
  String get skillRead => 'Reading to understand';

  @override
  String get skillSounds => 'Hearing sound differences';

  @override
  String get skillFeelings => 'Recognizing feelings';

  @override
  String get skillChoices => 'Making choices with others';

  @override
  String get skillKeepTrying => 'Keeping at a task';

  @override
  String get skillSpeak => 'Saying sounds';

  @override
  String get skillExpress => 'Expressing ideas';

  @override
  String get skillConversation => 'Taking turns in conversation';

  @override
  String get copyPatternInstructions =>
      'Watch the blocks light up one by one. Then tap the same blocks in the same order.';

  @override
  String get copyPatternWatch => 'Watch the pattern...';

  @override
  String get copyPatternTap => 'Your turn! Tap the blocks in order.';

  @override
  String copyPatternRound(int current, int total) {
    return 'Pattern $current of $total';
  }

  @override
  String copyPatternProgress(int tapped, int total) {
    return 'Tapped $tapped of $total';
  }

  @override
  String copyPatternBlockLabel(int number) {
    return 'Block $number';
  }

  @override
  String get teacherClassesTitle => 'Classes';

  @override
  String get teacherSharedLearnersTitle => 'Shared learners';

  @override
  String get teacherCreateClass => 'Create class';

  @override
  String get teacherClassNameHint => 'Class name (e.g., Grade 2 Morning)';

  @override
  String get teacherClassNameRequired => 'Please write a class name.';

  @override
  String get teacherNoClasses =>
      'No classes yet. Create a class to group learners and assign games together.';

  @override
  String teacherClassEligibleCount(int count) {
    return 'Active learners: $count';
  }

  @override
  String teacherClassUnavailableCount(int count) {
    return 'Unavailable: $count';
  }

  @override
  String get teacherAddLearner => 'Add learner';

  @override
  String get teacherNoMoreLearners =>
      'All shared learners are already in this class.';

  @override
  String get teacherAssignToClass => 'Assign to class';

  @override
  String get teacherSelectLearners => 'Choose learners';

  @override
  String get teacherSelectOneLearner => 'Choose at least one learner.';

  @override
  String get teacherClassNoLearners =>
      'No learners in this class yet. Add learners who are shared with you.';

  @override
  String get teacherLearnerUnavailableTitle => 'Learner access unavailable';

  @override
  String get teacherLearnerUnavailableBody =>
      'Sharing for this learner was paused or removed. Private details are not shown.';

  @override
  String get teacherRemoveFromClass => 'Remove from class';

  @override
  String get teacherRemoveLearnerConfirm =>
      'Remove this learner from the class?';

  @override
  String teacherAssignedSummary(int count) {
    return 'Assignments saved: $count';
  }

  @override
  String get teacherAssignedAlreadySent =>
      'This group assignment was already saved.';

  @override
  String get historyTitle => 'Learning history';

  @override
  String get historyLoading => 'Loading learning history...';

  @override
  String get historyFilterAll => 'All time';

  @override
  String get historyFilter7Days => 'Last 7 days';

  @override
  String get historyFilter30Days => 'Last 30 days';

  @override
  String get historyEmptyAll =>
      'No activities recorded yet. Completed, skipped, and assigned games will appear here.';

  @override
  String get historyEmptyRange =>
      'No activities recorded in this time range. Try a wider time filter.';

  @override
  String historyCompletedDaysList(String days) {
    return 'Completed Week 1 days: $days';
  }

  @override
  String get historyNextHeading => 'What to practise next';

  @override
  String historyNextAssigned(String games) {
    return 'Assigned by teacher: $games';
  }

  @override
  String historyNextPlanFocus(String areas) {
    return 'Current focus areas: $areas';
  }

  @override
  String get historyBaselineRecorded =>
      'Starting point saved from Week 1. Future check-ins compare progress only to your child’s own starting point.';

  @override
  String historyBaselineRecheckNote(int steady, int total) {
    return 'Compared with your child’s own starting point, $steady of $total areas are steady or growing.';
  }

  @override
  String get historyCategoryWeek1 => 'Week 1';

  @override
  String historyCategoryWeek1Day(int day) {
    return 'Week 1 · Day $day';
  }

  @override
  String get historyCategoryAssigned => 'Assigned practice';

  @override
  String get historyCategoryPractice => 'Practice';

  @override
  String historyCategoryRecheck(int number) {
    return 'Check-in $number';
  }

  @override
  String get historyStatusCompleted => 'Completed';

  @override
  String get historyStatusSkipped => 'Skipped';

  @override
  String get historyStatusStopped => 'Stopped early';

  @override
  String get historyStatusAssigned => 'Assigned';

  @override
  String get historyDescStars =>
      'Practised staying focused and pausing before tapping.';

  @override
  String get historyDescPond =>
      'Practised watching calmly and noticing targets.';

  @override
  String get historyDescWhichWord =>
      'Practised listening closely to similar-sounding words.';

  @override
  String get historyDescCopyPattern =>
      'Practised remembering and repeating a sequence of blocks.';

  @override
  String get historyDescSensory =>
      'Set comfortable sound, colour, and pace preferences.';

  @override
  String get historyDescDefault =>
      'Spent time practising everyday learning skills in Safar.';

  @override
  String get adminTabStaff => 'Staff directory';

  @override
  String get adminTabReviews => 'Review queue';

  @override
  String get adminAddStaff => 'Add staff member';

  @override
  String get adminStaffNameHint => 'Full name (e.g., Demo Teacher Two)';

  @override
  String get adminStaffNameRequired => 'Please enter a name.';

  @override
  String get adminStaffPhoneHint => 'Phone number (e.g., +923001234567)';

  @override
  String get adminStaffPhoneRequired => 'Please enter a valid phone number.';

  @override
  String get adminStaffPhoneExists =>
      'An account with this phone number already exists.';

  @override
  String get adminFilterAll => 'All';

  @override
  String get adminFilterActive => 'Active';

  @override
  String get adminFilterDeactivated => 'Deactivated';

  @override
  String get adminStatusActive => 'Active';

  @override
  String get adminStatusDeactivated => 'Deactivated';

  @override
  String get adminDeactivateConfirm =>
      'Deactivating this account immediately ends all active sessions and prevents future sign-in.';

  @override
  String get adminDeactivateReasonHint => 'Reason for deactivation';

  @override
  String get adminDeactivateReasonRequired =>
      'Write a reason before deactivating.';

  @override
  String get adminAuditTitle => 'Account audit trail';

  @override
  String get adminAuditButton => 'Audit trail';

  @override
  String get adminAuditCreated => 'Account created';

  @override
  String get adminAuditDeactivated => 'Account deactivated';

  @override
  String get adminAuditEmpty => 'No audit entries recorded yet.';

  @override
  String get adminLoadMore => 'Load more';

  @override
  String get adminQueueSafety => 'Safety flags';

  @override
  String get adminQueueSupport => 'Support signals';

  @override
  String get adminStatusOpen => 'Open';

  @override
  String get adminStatusReviewed => 'Reviewed';

  @override
  String get adminStatusReferred => 'Referred';

  @override
  String get adminStatusDismissed => 'Dismissed';

  @override
  String get adminStatusPending => 'Pending review';

  @override
  String get adminStatusConfirmed => 'Confirmed';

  @override
  String get adminNoReviewItems => 'No items in this review queue right now.';

  @override
  String get adminReviewActionTitle => 'Confirm review action';

  @override
  String get adminReviewNoteHint => 'Optional review note';

  @override
  String get adminReviewMarkReviewed => 'Mark reviewed';

  @override
  String get adminReviewMarkReferred => 'Mark referred';

  @override
  String get adminReviewMarkDismissed => 'Dismiss';

  @override
  String get adminReviewConfirmSignal => 'Confirm signal';

  @override
  String get adminReviewSignalPrompt =>
      'Update this support signal’s status? This review is recorded with your admin account.';

  @override
  String adminChildRef(String id) {
    return 'Child ID: $id';
  }

  @override
  String get adminTabAudit => 'Access history';

  @override
  String get adminTabContent => 'Content review';

  @override
  String get auditStaffId => 'Staff ID';

  @override
  String get auditApply => 'Apply filters';

  @override
  String get auditActionGrant => 'Access granted';

  @override
  String get auditActionRevoke => 'Access revoked';

  @override
  String get auditActionStaffCreated => 'Staff created';

  @override
  String get auditActionStaffDeactivated => 'Staff deactivated';

  @override
  String get auditActionChildAccess => 'Child access';

  @override
  String get auditOutcomeGranted => 'Granted';

  @override
  String get auditOutcomeDenied => 'Denied';

  @override
  String get auditOutcomeRecorded => 'Recorded';

  @override
  String get auditFilterFromDate => 'From date';

  @override
  String get auditFilterToDate => 'To date';

  @override
  String get auditClearFilters => 'Clear filters';

  @override
  String get auditNoEvents => 'No audit events match these filters.';

  @override
  String get auditDetailTitle => 'Audit event details';

  @override
  String auditActorLabel(String name) {
    return 'Actor: $name';
  }

  @override
  String auditTargetLabel(String name) {
    return 'Target: $name';
  }

  @override
  String get contentNewDraft => 'New draft version';

  @override
  String get contentVersionHint => 'Version (e.g., 2026.12.2)';

  @override
  String get contentVersionRequired => 'Write a version like 2026.12.2.';

  @override
  String get contentVersionExists =>
      'This content version already exists for the activity.';

  @override
  String get contentStatusDraft => 'Draft';

  @override
  String get contentStatusApproved => 'Approved';

  @override
  String get contentStatusPublished => 'Published';

  @override
  String get contentSourceBuiltin => 'Built-in';

  @override
  String get contentLocalesReady => 'Approved locales ready';

  @override
  String get contentLocalesMissing => 'Approved locales missing';

  @override
  String get contentAssetsReady => 'Assets ready';

  @override
  String get contentAssetsMissing => 'Assets missing';

  @override
  String get contentApproveButton => 'Approve';

  @override
  String get contentApproveTitle => 'Approve content draft';

  @override
  String get contentApproveNoteHint => 'Approval review note';

  @override
  String get contentApproveNoteRequired =>
      'Write an approval note before saving.';

  @override
  String get contentPublishButton => 'Publish';

  @override
  String get contentPublishTitle => 'Publish content version';

  @override
  String get contentPublishConfirm =>
      'Publish this approved version? New runs will use it, while active runs continue on their original version.';

  @override
  String get contentNoVersions => 'No content versions match this filter.';

  @override
  String get calendarCancelled =>
      'This assignment was cancelled and cannot be changed.';

  @override
  String get calendarCompleted => 'Completed assignments cannot be changed.';

  @override
  String get calendarRevoked =>
      'Teacher access to this child has been revoked.';

  @override
  String get teacherCalendarTitle => 'Calendar & follow-ups';

  @override
  String get teacherCoverageTitle => 'Practice coverage';

  @override
  String get teacherBucketUpcoming => 'Upcoming';

  @override
  String get teacherBucketPastDue => 'Past due';

  @override
  String get teacherBucketCompleted => 'Completed';

  @override
  String get teacherBucketCancelled => 'Cancelled';

  @override
  String get teacherNoAssignmentsInBucket =>
      'No assignments in this view right now.';

  @override
  String get teacherRescheduleButton => 'Reschedule';

  @override
  String get teacherRescheduleTitle => 'Update due date';

  @override
  String get teacherRescheduleNoteHint => 'Optional note for this change';

  @override
  String get teacherCancelAssignmentButton => 'Cancel';

  @override
  String get teacherCancelAssignmentTitle => 'Cancel practice assignment';

  @override
  String get teacherCancelAssignmentConfirm =>
      'Cancel this pending assignment? It will leave the child’s active list while keeping history and Week 1 intact.';

  @override
  String get teacherClearDueDate => 'Remove due date';

  @override
  String teacherAssignmentHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count updates recorded',
      one: '1 update recorded',
    );
    return '$_temp0';
  }

  @override
  String teacherCoverageProgress(int completed, int assigned) {
    return '$completed of $assigned completed';
  }

  @override
  String teacherCoveragePendingCount(int count) {
    return '$count pending';
  }

  @override
  String teacherCoveragePastDueCount(int count) {
    return '$count past due';
  }

  @override
  String get teacherCoverageAllClasses => 'All classes';

  @override
  String get teacherCoverageAllGames => 'All games';

  @override
  String get teacherCoverageByGame => 'By game';

  @override
  String get teacherCoverageFollowUps => 'Needs follow-up';

  @override
  String get teacherCoverageNoData =>
      'No eligible assignments match these filters.';

  @override
  String get teacherCoverageAllCaughtUp =>
      'No pending follow-ups for these filters.';

  @override
  String get therapistTabReview => 'Progress & plan';

  @override
  String get therapistTabGoals => 'Goals & follow-ups';

  @override
  String get therapistTabNotes => 'Practice notes';

  @override
  String get therapistAddGoal => 'Add learning goal';

  @override
  String get therapistGoalTitleHint =>
      'Learning goal (e.g., Practise calm listening twice a week)';

  @override
  String get therapistGoalTitleRequired =>
      'Write a learning goal before saving.';

  @override
  String get therapistGoalSuggestedGame => 'Suggested practice game (optional)';

  @override
  String get therapistGoalNoGame => 'No specific game';

  @override
  String get therapistGoalFollowUpOptional => 'Add follow-up date (optional)';

  @override
  String get therapistGoalNoteHint => 'Optional note';

  @override
  String therapistGoalFollowUpLabel(String date) {
    return 'Follow-up: $date';
  }

  @override
  String get therapistGoalDue => 'Follow-up due';

  @override
  String therapistGoalUpdatedBy(String name) {
    return 'Updated by $name';
  }

  @override
  String get therapistGoalMarkReviewed => 'Mark reviewed';

  @override
  String get therapistGoalReopen => 'Reopen goal';

  @override
  String get therapistGoalHistoryTitle => 'Goal history';

  @override
  String get therapistGoalHistoryButton => 'History';

  @override
  String get therapistGoalNoItems => 'No practice goals in this view yet.';

  @override
  String get therapistGoalActionCreated => 'Goal created';

  @override
  String get therapistGoalActionUpdated => 'Goal updated';

  @override
  String get therapistGoalActionReviewed => 'Marked reviewed';

  @override
  String get therapistGoalActionReopened => 'Goal reopened';

  @override
  String get therapistNewNote => 'New practice note';

  @override
  String get therapistEditDraft => 'Edit draft';

  @override
  String get therapistNoteStatusDraft => 'Draft (private)';

  @override
  String get therapistNoteStatusShared => 'Shared with guardian';

  @override
  String get therapistNoteFilterDrafts => 'Drafts';

  @override
  String get therapistNoteFilterShared => 'Shared';

  @override
  String get therapistNoteActivityOptional => 'Related activity (optional)';

  @override
  String get therapistNoteWhatHelpedLabel => 'What helped';

  @override
  String get therapistNoteWhatHelpedHint =>
      'Describe what helped the child during practice';

  @override
  String get therapistNoteTryNextLabel => 'What to try next';

  @override
  String get therapistNoteTryNextHint =>
      'Suggest a simple, encouraging next step at home';

  @override
  String get therapistNoteFieldsRequired =>
      'Fill in both What helped and What to try next.';

  @override
  String get therapistNotePreviewShare => 'Preview & share';

  @override
  String get therapistNotePreviewTitle => 'Guardian preview';

  @override
  String get therapistNotePreviewIntro =>
      'This is exactly how the child’s guardian will see this note in Learning history. Once shared, it cannot be edited.';

  @override
  String get therapistNoteConfirmShare => 'Share with guardian';

  @override
  String get therapistNoteNoItems => 'No practice notes in this view yet.';

  @override
  String get guardianSharedNotesHeading => 'Notes from your care team';

  @override
  String guardianSharedNoteBy(String name, String date) {
    return 'Shared by $name · $date';
  }

  @override
  String get audioConsentOffNotice =>
      'Voice recordings are turned off for this child. You can skip this step and keep playing everything else.';

  @override
  String get audioMicDeniedNotice =>
      'Microphone access is turned off right now. You can skip this step anytime.';

  @override
  String get audioMicUnavailableNotice =>
      'A microphone is not available on this device. You can skip this step anytime.';

  @override
  String get audioRecordStart => 'Start recording';

  @override
  String get audioRecordStop => 'Stop recording';

  @override
  String get audioRecordingInProgress => 'Listening... tap Stop when done.';

  @override
  String get audioPlayBack => 'Listen back';

  @override
  String get audioStopPlayback => 'Stop playback';

  @override
  String get audioRecordAgain => 'Record again';

  @override
  String get audioSaveUpload => 'Save recording';

  @override
  String get devAccounts => 'Development accounts';

  @override
  String get devAccountGuardian => 'Guardian';

  @override
  String get devAccountTeacher => 'Teacher';

  @override
  String get devAccountTherapist => 'Therapist';

  @override
  String get devAccountAdmin => 'Admin';

  @override
  String get audioConsentCheckFailed =>
      'Couldn’t check audio consent. Try again or skip this step.';

  @override
  String get audioRecordingFailed => 'Couldn’t record audio. Please try again.';

  @override
  String get audioPlaybackFailed =>
      'Couldn’t play the recording. You can still save it or record again.';

  @override
  String get audioPreparingUpload => 'Preparing upload…';

  @override
  String get audioUploading => 'Uploading recording…';

  @override
  String get audioAttaching => 'Attaching recording…';

  @override
  String get audioPrepareFailed =>
      'Couldn’t prepare the upload. Please try again.';

  @override
  String get audioUploadFailed =>
      'Couldn’t upload the recording. Please try again.';

  @override
  String get audioAttachFailed =>
      'Couldn’t attach the recording. Please try again.';

  @override
  String get audioCopyStorageKey => 'Copy storage key';

  @override
  String get audioStorageKeyCopied => 'Storage key copied.';

  @override
  String get audioStorageKeyCopyFailed =>
      'Couldn’t copy the storage key. You can select and copy it manually.';

  @override
  String get audioUploadSaved => 'Recording saved safely.';

  @override
  String get audioUploadRetry => 'Try upload again';

  @override
  String get audioSkipNeutral => 'Skip this step';

  @override
  String audioClipReady(String seconds) {
    return 'Clip ready ($seconds s · 16 kHz WAV)';
  }

  @override
  String get debugVoiceCheckTitle => 'Try Speak This Line';

  @override
  String get debugVoiceCheckSubtitle =>
      'Record a practice line and check its transcript. This leaves Week 1 progress as it is.';

  @override
  String get debugVoiceCheckPrompt =>
      'Say a short test phrase aloud (for example: \"The sun is bright today\"), play it back, and save to verify upload.';

  @override
  String get debugVoiceCheckSkipped =>
      'Step skipped cleanly — no recording was uploaded.';

  @override
  String get speakTextInstruction => 'Read the line aloud when you’re ready.';

  @override
  String get speakTextPrompt => 'The sun is bright today.';

  @override
  String get speechTranscriptPending =>
      'Recording saved. The transcript is pending.';

  @override
  String get speechTranscriptUnavailable =>
      'A transcript is unavailable. The recording can still be reviewed by a therapist.';

  @override
  String get speechCheckTranscript => 'Check transcript';

  @override
  String get speechReviewsTitle => 'Speech review';

  @override
  String get speechReviewsEmpty =>
      'There are no recordings available to review.';

  @override
  String get speechPracticeClip => 'Practice recording';

  @override
  String get speechRate => 'Rate recording';

  @override
  String get speechRatingWhole => 'Whole line heard';

  @override
  String get speechRatingPart => 'Part of the line heard';

  @override
  String get speechRatingUnable => 'Unable to rate';
}
