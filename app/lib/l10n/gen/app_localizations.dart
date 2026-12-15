import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ur'),
    Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
  ];

  /// No description provided for @adminWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String adminWelcome(String name);

  /// No description provided for @adminDirectory.
  ///
  /// In en, this message translates to:
  /// **'Staff directory'**
  String get adminDirectory;

  /// No description provided for @adminCreate.
  ///
  /// In en, this message translates to:
  /// **'Create staff account'**
  String get adminCreate;

  /// No description provided for @adminReviews.
  ///
  /// In en, this message translates to:
  /// **'Review workspace'**
  String get adminReviews;

  /// No description provided for @adminOverview.
  ///
  /// In en, this message translates to:
  /// **'Staff overview'**
  String get adminOverview;

  /// No description provided for @adminTotal.
  ///
  /// In en, this message translates to:
  /// **'Total staff'**
  String get adminTotal;

  /// No description provided for @adminActiveStaff.
  ///
  /// In en, this message translates to:
  /// **'Active staff'**
  String get adminActiveStaff;

  /// No description provided for @adminTeachers.
  ///
  /// In en, this message translates to:
  /// **'Teachers'**
  String get adminTeachers;

  /// No description provided for @adminTherapists.
  ///
  /// In en, this message translates to:
  /// **'Therapists'**
  String get adminTherapists;

  /// No description provided for @adminInactiveStaff.
  ///
  /// In en, this message translates to:
  /// **'Deactivated staff'**
  String get adminInactiveStaff;

  /// No description provided for @adminSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name or phone'**
  String get adminSearch;

  /// No description provided for @adminRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get adminRole;

  /// No description provided for @adminStatus.
  ///
  /// In en, this message translates to:
  /// **'Account status'**
  String get adminStatus;

  /// No description provided for @adminAllRoles.
  ///
  /// In en, this message translates to:
  /// **'All roles'**
  String get adminAllRoles;

  /// No description provided for @adminAllStatuses.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get adminAllStatuses;

  /// No description provided for @adminActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminActive;

  /// No description provided for @adminInactive.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get adminInactive;

  /// No description provided for @adminNoStaff.
  ///
  /// In en, this message translates to:
  /// **'No staff match your search or filters.'**
  String get adminNoStaff;

  /// No description provided for @adminDirectoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No staff accounts to display.'**
  String get adminDirectoryEmpty;

  /// No description provided for @adminClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get adminClearFilters;

  /// No description provided for @adminPageRange.
  ///
  /// In en, this message translates to:
  /// **'{first}–{last} of {total}'**
  String adminPageRange(int first, int last, int total);

  /// No description provided for @adminPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get adminPrevious;

  /// No description provided for @adminNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get adminNext;

  /// No description provided for @adminStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Staff member'**
  String get adminStaffMember;

  /// No description provided for @adminActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get adminActions;

  /// No description provided for @adminDetails.
  ///
  /// In en, this message translates to:
  /// **'Account details'**
  String get adminDetails;

  /// No description provided for @adminDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get adminDeactivate;

  /// No description provided for @adminName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get adminName;

  /// No description provided for @adminNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the staff member’s full name.'**
  String get adminNameRequired;

  /// No description provided for @adminRoleRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a staff role.'**
  String get adminRoleRequired;

  /// No description provided for @adminSelectRole.
  ///
  /// In en, this message translates to:
  /// **'Choose a role'**
  String get adminSelectRole;

  /// No description provided for @adminCreated.
  ///
  /// In en, this message translates to:
  /// **'Staff account created.'**
  String get adminCreated;

  /// No description provided for @adminDuplicate.
  ///
  /// In en, this message translates to:
  /// **'An account already uses this mobile number.'**
  String get adminDuplicate;

  /// No description provided for @adminInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the details and try again.'**
  String get adminInvalid;

  /// No description provided for @adminRestricted.
  ///
  /// In en, this message translates to:
  /// **'You need an active admin account to open this page.'**
  String get adminRestricted;

  /// No description provided for @adminMissing.
  ///
  /// In en, this message translates to:
  /// **'This staff account could not be found.'**
  String get adminMissing;

  /// No description provided for @adminCannotDeactivate.
  ///
  /// In en, this message translates to:
  /// **'This account cannot be deactivated. Your own account and the last active admin are protected.'**
  String get adminCannotDeactivate;

  /// No description provided for @adminCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created on'**
  String get adminCreatedAt;

  /// No description provided for @adminDeactivatedAt.
  ///
  /// In en, this message translates to:
  /// **'Deactivated on'**
  String get adminDeactivatedAt;

  /// No description provided for @adminDeactivatedBy.
  ///
  /// In en, this message translates to:
  /// **'Deactivated by (admin ID)'**
  String get adminDeactivatedBy;

  /// No description provided for @adminDeactivateReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for deactivation'**
  String get adminDeactivateReason;

  /// No description provided for @adminDeactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Deactivate account?'**
  String get adminDeactivateTitle;

  /// No description provided for @adminSessionWarning.
  ///
  /// In en, this message translates to:
  /// **'All active sessions for this person will end immediately. They will no longer be able to sign in.'**
  String get adminSessionWarning;

  /// No description provided for @adminReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a reason to deactivate this account.'**
  String get adminReasonRequired;

  /// No description provided for @adminConfirmDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Confirm deactivation'**
  String get adminConfirmDeactivate;

  /// No description provided for @adminDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Staff account deactivated.'**
  String get adminDeactivated;

  /// No description provided for @adminNoQueues.
  ///
  /// In en, this message translates to:
  /// **'No review queues available'**
  String get adminNoQueues;

  /// No description provided for @adminReviewApproval.
  ///
  /// In en, this message translates to:
  /// **'Approved queues will appear here.'**
  String get adminReviewApproval;

  /// No description provided for @adminQueueUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update Safar to open the available review queues.'**
  String get adminQueueUpdate;

  /// No description provided for @loginPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get loginPhoneLabel;

  /// No description provided for @loginCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Check your messages'**
  String get loginCodeLabel;

  /// No description provided for @loginCodeField.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get loginCodeField;

  /// No description provided for @loginSending.
  ///
  /// In en, this message translates to:
  /// **'Sending code…'**
  String get loginSending;

  /// No description provided for @loginChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking code…'**
  String get loginChecking;

  /// No description provided for @loginResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get loginResend;

  /// No description provided for @loginResent.
  ///
  /// In en, this message translates to:
  /// **'A new code was sent. Use the latest code.'**
  String get loginResent;

  /// No description provided for @onbSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving answers…'**
  String get onbSaving;

  /// No description provided for @gameComplete.
  ///
  /// In en, this message translates to:
  /// **'Activity finished'**
  String get gameComplete;

  /// No description provided for @gameStopped.
  ///
  /// In en, this message translates to:
  /// **'Activity stopped'**
  String get gameStopped;

  /// No description provided for @gamePaused.
  ///
  /// In en, this message translates to:
  /// **'Game paused'**
  String get gamePaused;

  /// No description provided for @gamePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get gamePause;

  /// No description provided for @wordReplay.
  ///
  /// In en, this message translates to:
  /// **'Play word again'**
  String get wordReplay;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @comfortTitle.
  ///
  /// In en, this message translates to:
  /// **'Comfort & accessibility'**
  String get comfortTitle;

  /// No description provided for @comfortCalmMode.
  ///
  /// In en, this message translates to:
  /// **'Calm colors'**
  String get comfortCalmMode;

  /// No description provided for @comfortCalmModeHelp.
  ///
  /// In en, this message translates to:
  /// **'Use softer, lower-contrast card backgrounds.'**
  String get comfortCalmModeHelp;

  /// No description provided for @comfortReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get comfortReducedMotion;

  /// No description provided for @comfortReducedMotionHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn off screen animations and transitions.'**
  String get comfortReducedMotionHelp;

  /// No description provided for @comfortLargeText.
  ///
  /// In en, this message translates to:
  /// **'Larger text'**
  String get comfortLargeText;

  /// No description provided for @comfortLargeTextHelp.
  ///
  /// In en, this message translates to:
  /// **'Increase text size across screens.'**
  String get comfortLargeTextHelp;

  /// No description provided for @comfortSound.
  ///
  /// In en, this message translates to:
  /// **'Sound on'**
  String get comfortSound;

  /// No description provided for @comfortSoundHelp.
  ///
  /// In en, this message translates to:
  /// **'Play spoken word prompts during listening activities.'**
  String get comfortSoundHelp;

  /// No description provided for @comfortSoundMutedNotice.
  ///
  /// In en, this message translates to:
  /// **'Sound is turned off in Settings. Turn sound on to hear the word.'**
  String get comfortSoundMutedNotice;

  /// No description provided for @comfortTurnSoundOn.
  ///
  /// In en, this message translates to:
  /// **'Turn sound on'**
  String get comfortTurnSoundOn;

  /// No description provided for @syncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncTitle;

  /// No description provided for @syncSending.
  ///
  /// In en, this message translates to:
  /// **'Syncing saved activity…'**
  String get syncSending;

  /// No description provided for @syncClear.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting to sync on this device.'**
  String get syncClear;

  /// No description provided for @syncHeld.
  ///
  /// In en, this message translates to:
  /// **'Some activity could not be sent. It is still on this device.'**
  String get syncHeld;

  /// No description provided for @syncPending.
  ///
  /// In en, this message translates to:
  /// **'Activity is saved on this device and waiting to sync.'**
  String get syncPending;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Safar couldn’t sync. Your activity is still on this device.'**
  String get syncUnavailable;

  /// No description provided for @syncStateSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get syncStateSynced;

  /// No description provided for @syncStateSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on device'**
  String get syncStateSaved;

  /// No description provided for @syncStateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get syncStateWaiting;

  /// No description provided for @syncStateSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get syncStateSending;

  /// No description provided for @syncStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get syncStateFailed;

  /// No description provided for @syncStateHeld.
  ///
  /// In en, this message translates to:
  /// **'Held back'**
  String get syncStateHeld;

  /// No description provided for @syncPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} saved items waiting to sync.'**
  String syncPendingCount(int count);

  /// No description provided for @syncAllDone.
  ///
  /// In en, this message translates to:
  /// **'All saved results have synced.'**
  String get syncAllDone;

  /// No description provided for @reconnectAction.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnectAction;

  /// No description provided for @reconnectAndSync.
  ///
  /// In en, this message translates to:
  /// **'Reconnect and sync'**
  String get reconnectAndSync;

  /// No description provided for @reconnectAndSave.
  ///
  /// In en, this message translates to:
  /// **'Reconnect and save'**
  String get reconnectAndSave;

  /// No description provided for @reconnectAndStart.
  ///
  /// In en, this message translates to:
  /// **'Reconnect and start'**
  String get reconnectAndStart;

  /// No description provided for @offlineSetupSaved.
  ///
  /// In en, this message translates to:
  /// **'Your answers are saved on this device. Connect to the internet to finish setup.'**
  String get offlineSetupSaved;

  /// No description provided for @offlineStartNeeded.
  ///
  /// In en, this message translates to:
  /// **'Starting a new activity needs an internet connection. Your saved progress is safe.'**
  String get offlineStartNeeded;

  /// No description provided for @offlineResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved activity on this device'**
  String get offlineResumeTitle;

  /// No description provided for @offlineResumeBody.
  ///
  /// In en, this message translates to:
  /// **'You can continue {activity} offline. Results will sync when you reconnect.'**
  String offlineResumeBody(String activity);

  /// No description provided for @offlineResumeButton.
  ///
  /// In en, this message translates to:
  /// **'Continue saved activity'**
  String get offlineResumeButton;

  /// No description provided for @todayStartFresh.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get todayStartFresh;

  /// No description provided for @loadingLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loadingLabel;

  /// No description provided for @todayNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get todayNext;

  /// No description provided for @todayStartConflict.
  ///
  /// In en, this message translates to:
  /// **'This start request conflicts with an earlier one. Ask a guardian for help.'**
  String get todayStartConflict;

  /// No description provided for @todayPlan.
  ///
  /// In en, this message translates to:
  /// **'Practice plan'**
  String get todayPlan;

  /// No description provided for @pondInstructions.
  ///
  /// In en, this message translates to:
  /// **'Tap when you see a fish. If you see a leaf, wait quietly for the next picture.'**
  String get pondInstructions;

  /// No description provided for @pondFish.
  ///
  /// In en, this message translates to:
  /// **'Fish'**
  String get pondFish;

  /// No description provided for @pondLeaf.
  ///
  /// In en, this message translates to:
  /// **'Leaf'**
  String get pondLeaf;

  /// No description provided for @wordInstructions.
  ///
  /// In en, this message translates to:
  /// **'Listen to a word in English, then tap the picture that matches it.'**
  String get wordInstructions;

  /// No description provided for @wordListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get wordListen;

  /// No description provided for @wordAudioError.
  ///
  /// In en, this message translates to:
  /// **'The word could not play. Tap Listen to try again.'**
  String get wordAudioError;

  /// No description provided for @wordCat.
  ///
  /// In en, this message translates to:
  /// **'Cat'**
  String get wordCat;

  /// No description provided for @wordBat.
  ///
  /// In en, this message translates to:
  /// **'Bat'**
  String get wordBat;

  /// No description provided for @wordCoat.
  ///
  /// In en, this message translates to:
  /// **'Coat'**
  String get wordCoat;

  /// No description provided for @wordGoat.
  ///
  /// In en, this message translates to:
  /// **'Goat'**
  String get wordGoat;

  /// No description provided for @wordBear.
  ///
  /// In en, this message translates to:
  /// **'Bear'**
  String get wordBear;

  /// No description provided for @wordPear.
  ///
  /// In en, this message translates to:
  /// **'Pear'**
  String get wordPear;

  /// No description provided for @wordChair.
  ///
  /// In en, this message translates to:
  /// **'Chair'**
  String get wordChair;

  /// No description provided for @wordHair.
  ///
  /// In en, this message translates to:
  /// **'Hair'**
  String get wordHair;

  /// No description provided for @wordLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get wordLight;

  /// No description provided for @wordKite.
  ///
  /// In en, this message translates to:
  /// **'Kite'**
  String get wordKite;

  /// No description provided for @viewProgress.
  ///
  /// In en, this message translates to:
  /// **'View progress'**
  String get viewProgress;

  /// No description provided for @week1ProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Week 1 progress'**
  String get week1ProgressTitle;

  /// No description provided for @week1NoDays.
  ///
  /// In en, this message translates to:
  /// **'No days completed yet.'**
  String get week1NoDays;

  /// No description provided for @week1Day.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String week1Day(int day);

  /// No description provided for @week1Complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get week1Complete;

  /// No description provided for @week1NotComplete.
  ///
  /// In en, this message translates to:
  /// **'Not completed yet'**
  String get week1NotComplete;

  /// No description provided for @progressNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get progressNextTitle;

  /// No description provided for @progressNextWeek1.
  ///
  /// In en, this message translates to:
  /// **'Continue Week 1 with Day {day}.'**
  String progressNextWeek1(int day);

  /// No description provided for @progressNextPlan.
  ///
  /// In en, this message translates to:
  /// **'Week 1 is complete. Practice plan activities are ready.'**
  String get progressNextPlan;

  /// No description provided for @progressNextRecheck.
  ///
  /// In en, this message translates to:
  /// **'Check-in {sequence} is due. {remaining} activities left.'**
  String progressNextRecheck(int sequence, int remaining);

  /// No description provided for @progressOpenToday.
  ///
  /// In en, this message translates to:
  /// **'Open Today'**
  String get progressOpenToday;

  /// No description provided for @progressDaysSummary.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {total} days completed'**
  String progressDaysSummary(int completed, int total);

  /// No description provided for @progressFinishedActivities.
  ///
  /// In en, this message translates to:
  /// **'Finished or skipped'**
  String get progressFinishedActivities;

  /// No description provided for @progressSuggestedGames.
  ///
  /// In en, this message translates to:
  /// **'Suggested games'**
  String get progressSuggestedGames;

  /// No description provided for @progressNoGames.
  ///
  /// In en, this message translates to:
  /// **'No games are ready to play right now.'**
  String get progressNoGames;

  /// No description provided for @progressUpcomingActivities.
  ///
  /// In en, this message translates to:
  /// **'Other activities in the schedule'**
  String get progressUpcomingActivities;

  /// No description provided for @progressCurrentActivities.
  ///
  /// In en, this message translates to:
  /// **'Current activities'**
  String get progressCurrentActivities;

  /// No description provided for @progressOptionalPractice.
  ///
  /// In en, this message translates to:
  /// **'Optional practice'**
  String get progressOptionalPractice;

  /// No description provided for @progressPracticeAreas.
  ///
  /// In en, this message translates to:
  /// **'Practice areas'**
  String get progressPracticeAreas;

  /// No description provided for @progressPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice plan'**
  String get progressPlanTitle;

  /// No description provided for @progressPlanLocked.
  ///
  /// In en, this message translates to:
  /// **'Your child\'s practice plan unlocks after all 7 Week 1 days are complete.'**
  String get progressPlanLocked;

  /// No description provided for @progressPlanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No practice areas are listed in this plan yet.'**
  String get progressPlanEmpty;

  /// No description provided for @progressPlanUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Practice plan details aren\'t available right now.'**
  String get progressPlanUnavailable;

  /// No description provided for @progressScheduleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Today\'s activities aren\'t available right now.'**
  String get progressScheduleUnavailable;

  /// No description provided for @progressRecheckTitle.
  ///
  /// In en, this message translates to:
  /// **'6-week check-in'**
  String get progressRecheckTitle;

  /// No description provided for @progressRecheckCount.
  ///
  /// In en, this message translates to:
  /// **'{done} done, {remaining} remaining'**
  String progressRecheckCount(int done, int remaining);

  /// No description provided for @progressLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading progress and plan…'**
  String get progressLoading;

  /// No description provided for @todayLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading today\'s activities…'**
  String get todayLoading;

  /// No description provided for @todayNextWeek1.
  ///
  /// In en, this message translates to:
  /// **'Finish today\'s activities to complete Day {day}.'**
  String todayNextWeek1(int day);

  /// No description provided for @todayNextPlan.
  ///
  /// In en, this message translates to:
  /// **'Pick any practice activity below.'**
  String get todayNextPlan;

  /// No description provided for @todayNextRecheck.
  ///
  /// In en, this message translates to:
  /// **'Complete the check-in activities below to update the practice plan.'**
  String get todayNextRecheck;

  /// No description provided for @moduleFocusAttention.
  ///
  /// In en, this message translates to:
  /// **'Focus & attention'**
  String get moduleFocusAttention;

  /// No description provided for @moduleSpeechLanguage.
  ///
  /// In en, this message translates to:
  /// **'Speech & language'**
  String get moduleSpeechLanguage;

  /// No description provided for @moduleSocialEmotional.
  ///
  /// In en, this message translates to:
  /// **'Social & feelings'**
  String get moduleSocialEmotional;

  /// No description provided for @moduleConfidenceBuilder.
  ///
  /// In en, this message translates to:
  /// **'Confidence builder'**
  String get moduleConfidenceBuilder;

  /// No description provided for @moduleRoutineSensory.
  ///
  /// In en, this message translates to:
  /// **'Routine & comfort'**
  String get moduleRoutineSensory;

  /// No description provided for @onbSchoolNotFound.
  ///
  /// In en, this message translates to:
  /// **'That school is no longer available. Choose another or enter its name.'**
  String get onbSchoolNotFound;

  /// No description provided for @todayTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayTitle;

  /// No description provided for @todayDayOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {total}'**
  String todayDayOfTotal(int day, int total);

  /// No description provided for @todayRecheck.
  ///
  /// In en, this message translates to:
  /// **'Check-in activities'**
  String get todayRecheck;

  /// No description provided for @todayNoActivities.
  ///
  /// In en, this message translates to:
  /// **'There are no activities to play right now.'**
  String get todayNoActivities;

  /// No description provided for @todayReoffers.
  ///
  /// In en, this message translates to:
  /// **'Try again if you like'**
  String get todayReoffers;

  /// No description provided for @todayPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'This activity is coming soon.'**
  String get todayPlaceholder;

  /// No description provided for @todayPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get todayPlay;

  /// No description provided for @todayContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get todayContinue;

  /// No description provided for @todayContinueActivity.
  ///
  /// In en, this message translates to:
  /// **'Continue activity'**
  String get todayContinueActivity;

  /// No description provided for @todaySkip.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get todaySkip;

  /// No description provided for @todayFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish session'**
  String get todayFinish;

  /// No description provided for @todaySaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device. Waiting to sync.'**
  String get todaySaved;

  /// No description provided for @todayMoodBefore.
  ///
  /// In en, this message translates to:
  /// **'How do you feel before playing?'**
  String get todayMoodBefore;

  /// No description provided for @todayMoodAfter.
  ///
  /// In en, this message translates to:
  /// **'How do you feel after playing?'**
  String get todayMoodAfter;

  /// No description provided for @todayMoodSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip check-in'**
  String get todayMoodSkip;

  /// No description provided for @moodVeryLow.
  ///
  /// In en, this message translates to:
  /// **'Very low'**
  String get moodVeryLow;

  /// No description provided for @moodLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get moodLow;

  /// No description provided for @moodOkay.
  ///
  /// In en, this message translates to:
  /// **'Okay'**
  String get moodOkay;

  /// No description provided for @moodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get moodGood;

  /// No description provided for @moodVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Very good'**
  String get moodVeryGood;

  /// No description provided for @starsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stars, not clouds'**
  String get starsTitle;

  /// No description provided for @starsInstructions.
  ///
  /// In en, this message translates to:
  /// **'Tap the star. Wait when you see a cloud.'**
  String get starsInstructions;

  /// No description provided for @starsReady.
  ///
  /// In en, this message translates to:
  /// **'Start game'**
  String get starsReady;

  /// No description provided for @starsStop.
  ///
  /// In en, this message translates to:
  /// **'Stop for now'**
  String get starsStop;

  /// No description provided for @starsEffort.
  ///
  /// In en, this message translates to:
  /// **'Thanks for giving it a try!'**
  String get starsEffort;

  /// No description provided for @starsStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get starsStar;

  /// No description provided for @starsCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get starsCloud;

  /// No description provided for @starsWait.
  ///
  /// In en, this message translates to:
  /// **'Get ready'**
  String get starsWait;

  /// No description provided for @starsStorageError.
  ///
  /// In en, this message translates to:
  /// **'The response could not be saved. Try saving it again.'**
  String get starsStorageError;

  /// No description provided for @todayDone.
  ///
  /// In en, this message translates to:
  /// **'Done for now'**
  String get todayDone;

  /// No description provided for @todayBack.
  ///
  /// In en, this message translates to:
  /// **'Back to activities'**
  String get todayBack;

  /// No description provided for @activitySensory.
  ///
  /// In en, this message translates to:
  /// **'Comfort settings'**
  String get activitySensory;

  /// No description provided for @activityWhichWord.
  ///
  /// In en, this message translates to:
  /// **'Which word?'**
  String get activityWhichWord;

  /// No description provided for @activityPond.
  ///
  /// In en, this message translates to:
  /// **'Watch the pond'**
  String get activityPond;

  /// No description provided for @activityFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow the instructions'**
  String get activityFollow;

  /// No description provided for @activityCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the pattern'**
  String get activityCopy;

  /// No description provided for @activityStory.
  ///
  /// In en, this message translates to:
  /// **'Story and questions'**
  String get activityStory;

  /// No description provided for @activityRead.
  ///
  /// In en, this message translates to:
  /// **'Read and answer'**
  String get activityRead;

  /// No description provided for @activitySpeak.
  ///
  /// In en, this message translates to:
  /// **'Say this line'**
  String get activitySpeak;

  /// No description provided for @activityPicture.
  ///
  /// In en, this message translates to:
  /// **'Name the picture'**
  String get activityPicture;

  /// No description provided for @activityRetell.
  ///
  /// In en, this message translates to:
  /// **'Retell the story'**
  String get activityRetell;

  /// No description provided for @activityFeel.
  ///
  /// In en, this message translates to:
  /// **'How do they feel?'**
  String get activityFeel;

  /// No description provided for @activityWhat.
  ///
  /// In en, this message translates to:
  /// **'What would you do?'**
  String get activityWhat;

  /// No description provided for @activityOops.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get activityOops;

  /// No description provided for @activityLevel.
  ///
  /// In en, this message translates to:
  /// **'Choose a level'**
  String get activityLevel;

  /// No description provided for @activityAbout.
  ///
  /// In en, this message translates to:
  /// **'About me'**
  String get activityAbout;

  /// App name shown in the title bar.
  ///
  /// In en, this message translates to:
  /// **'Safar'**
  String get appTitle;

  /// Label on the language switch button.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// Endonym: always written in English, in every locale.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Endonym: always written in Urdu script, in every locale.
  ///
  /// In en, this message translates to:
  /// **'اردو'**
  String get languageUrdu;

  /// Endonym: always written in Latin script, in every locale.
  ///
  /// In en, this message translates to:
  /// **'Roman Urdu'**
  String get languageRomanUrdu;

  /// Title of the phone-number and code screens.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginTitle;

  /// Label above the phone number field.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get loginPhonePrompt;

  /// Shown when the phone number is not a Pakistani mobile number.
  ///
  /// In en, this message translates to:
  /// **'Please enter a Pakistani mobile number, like 0300 1234567.'**
  String get loginPhoneInvalid;

  /// Button that asks the server to send a login code by SMS.
  ///
  /// In en, this message translates to:
  /// **'Send me a code'**
  String get loginSendCode;

  /// Label above the code field.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code we sent to {phone}'**
  String loginCodePrompt(String phone);

  /// Shown when the code is not 6 digits.
  ///
  /// In en, this message translates to:
  /// **'The code has 6 digits.'**
  String get loginCodeInvalid;

  /// Button that checks the code.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginVerify;

  /// Goes back to the phone number screen.
  ///
  /// In en, this message translates to:
  /// **'Use a different number'**
  String get loginChangeNumber;

  /// The server refused the code (wrong, expired or too many tries).
  ///
  /// In en, this message translates to:
  /// **'That code didn\'t work. Please check it and try again.'**
  String get loginWrongCode;

  /// The server rate-limited code requests.
  ///
  /// In en, this message translates to:
  /// **'Too many codes were asked for. Please wait a few minutes and try again.'**
  String get loginTooManyRequests;

  /// Debug builds only: the code the development server returned.
  ///
  /// In en, this message translates to:
  /// **'Development code: {code}'**
  String loginDevCode(String code);

  /// Network error.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach Safar right now. Please check the internet and try again.'**
  String get errorNoConnection;

  /// Any other error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// Placeholder home screen after sign-in (foundations slice).
  ///
  /// In en, this message translates to:
  /// **'You are signed in.'**
  String get homeSignedIn;

  /// Sign-out button.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// Debug builds only: title of the event queue screen.
  ///
  /// In en, this message translates to:
  /// **'Event queue (debug)'**
  String get debugQueueTitle;

  /// Debug only: number of events not yet sent.
  ///
  /// In en, this message translates to:
  /// **'Waiting to send: {count}'**
  String debugQueuePending(int count);

  /// Debug only: events the server refused, kept on the device.
  ///
  /// In en, this message translates to:
  /// **'Held back (server refused): {count}'**
  String debugQueueParked(int count);

  /// Debug only: the last sync result.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {result}'**
  String debugLastSync(String result);

  /// Debug only: no sync has happened yet.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get debugNever;

  /// Debug only: sync the queue now.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get debugSyncNow;

  /// Debug only: field for the child the test events belong to.
  ///
  /// In en, this message translates to:
  /// **'Child ID'**
  String get debugChildId;

  /// Debug only: queue three test events.
  ///
  /// In en, this message translates to:
  /// **'Add 3 test events'**
  String get debugAddTestEvents;

  /// Debug only: opens the event queue screen.
  ///
  /// In en, this message translates to:
  /// **'Event queue'**
  String get debugOpenQueue;

  /// Onboarding progress line. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Question {current} of {total}'**
  String onbProgress(int current, int total);

  /// Goes to the previous question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onbBack;

  /// Goes to the next question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onbNext;

  /// Skips an optional question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onbSkip;

  /// Sends the onboarding answers. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Save and finish'**
  String get onbSubmit;

  /// Title of the flow for a sibling. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Add a child'**
  String get onbAddChildTitle;

  /// Options could not be loaded. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Can\'t load the choices right now. Please check the internet.'**
  String get onbOptionsFailed;

  /// Retry button. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// A single-choice question has no answer yet. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please choose one.'**
  String get onbChoiceRequired;

  /// Consent screen title. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Before we start'**
  String get onbConsentTitle;

  /// Consent intro. CONTENT: needs legal and native-speaker review. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Safar uses your answers to choose activities for your child. You can review these choices before you save.'**
  String get onbConsentIntro;

  /// Required consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'I agree to Safar\'s terms of use and privacy notice'**
  String get onbConsentTerms;

  /// Explains the terms toggle. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Required. Your child\'s information is kept private and is never shared without your permission.'**
  String get onbConsentTermsHelp;

  /// Audio consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Voice recordings'**
  String get onbConsentAudio;

  /// Explains audio consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Some activities ask your child to speak. Can Safar keep these recordings? If you say no, your child can still play everything else.'**
  String get onbConsentAudioHelp;

  /// Video consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get onbConsentVideo;

  /// Explains video consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Can Safar keep short videos from activities that use the camera? You can say no.'**
  String get onbConsentVideoHelp;

  /// Teacher-sharing consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Share with a teacher'**
  String get onbConsentTeacher;

  /// Explains teacher-sharing consent. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Let a teacher you invite see how your child is doing. You choose the teacher later.'**
  String get onbConsentTeacherHelp;

  /// Terms not accepted yet. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'To continue, please agree to the terms.'**
  String get onbConsentTermsRequired;

  /// Guardian screen title. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get onbGuardianTitle;

  /// Guardian name field. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get onbGuardianName;

  /// Relationship question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'You are the child\'s'**
  String get onbGuardianRelationship;

  /// Guardian name missing. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please write your name.'**
  String get onbGuardianNameRequired;

  /// Relationship option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Mother'**
  String get relMother;

  /// Relationship option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Father'**
  String get relFather;

  /// Relationship option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Guardian'**
  String get relGuardian;

  /// Relationship option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Teacher'**
  String get relTeacher;

  /// Child name question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'What is your child\'s name or nickname?'**
  String get onbChildNameTitle;

  /// Child name missing. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please write a name or nickname.'**
  String get onbChildNameRequired;

  /// DOB question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'When was your child born?'**
  String get onbDobTitle;

  /// Age range note. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Safar is made for children aged 5 to 12.'**
  String get onbDobHelp;

  /// Opens the date picker. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Choose the date'**
  String get onbDobPick;

  /// Re-opens the date picker. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Change the date'**
  String get onbDobChange;

  /// DOB missing. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please choose the date of birth.'**
  String get onbDobRequired;

  /// Age outside 5-12. Kind, addressed to the guardian, never the child. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Safar is made for children aged 5 to 12, so this date can\'t be used. Please check it.'**
  String get onbDobOutOfRange;

  /// Area question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Where do you live?'**
  String get onbAreaTitle;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Karachi'**
  String get areaKarachi;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Lahore'**
  String get areaLahore;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Islamabad'**
  String get areaIslamabad;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Rawalpindi'**
  String get areaRawalpindi;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Faisalabad'**
  String get areaFaisalabad;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Multan'**
  String get areaMultan;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Peshawar'**
  String get areaPeshawar;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Quetta'**
  String get areaQuetta;

  /// Area option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Somewhere else'**
  String get areaOther;

  /// Schooling question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Does your child go to school?'**
  String get onbSchoolingTitle;

  /// Schooling option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Yes, to a school'**
  String get schoolingSchool;

  /// Schooling option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'No, learns at home'**
  String get schoolingHome;

  /// School question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Which school?'**
  String get onbSchoolTitle;

  /// School search field. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Search by school name'**
  String get onbSchoolSearch;

  /// School search empty. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'No school found with that name.'**
  String get onbSchoolNoResults;

  /// Switches to typing a new school name. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'My child\'s school isn\'t in the list'**
  String get onbSchoolNotListed;

  /// Switches back to the school search. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Search the list instead'**
  String get onbSchoolBackToSearch;

  /// New school name field. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'School name'**
  String get onbSchoolNewName;

  /// School missing. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please pick the school, or write its name.'**
  String get onbSchoolRequired;

  /// Grade question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Which class is your child in?'**
  String get onbGradeTitle;

  /// Grade option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Playgroup'**
  String get gradePlaygroup;

  /// Grade option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Nursery'**
  String get gradeNursery;

  /// Grade option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Prep'**
  String get gradePrep;

  /// Numbered grade option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Class {number}'**
  String gradeClass(String number);

  /// Home languages question. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Which languages do you speak at home?'**
  String get onbLanguagesTitle;

  /// Multi-select hint. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Choose all that apply.'**
  String get onbLanguagesHelp;

  /// No language chosen. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Please choose at least one.'**
  String get onbLanguagesRequired;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Urdu'**
  String get langUrdu;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEnglish;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Punjabi'**
  String get langPunjabi;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Pashto'**
  String get langPashto;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Sindhi'**
  String get langSindhi;

  /// Language option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Another language'**
  String get langOther;

  /// Gender question (optional). First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Your child is a'**
  String get onbGenderTitle;

  /// Optional-question hint. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'You can skip this question.'**
  String get onbOptionalHelp;

  /// Gender option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Boy'**
  String get genderMale;

  /// Gender option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Girl'**
  String get genderFemale;

  /// Gender option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get genderOther;

  /// Gender option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderPreferNot;

  /// Avatar question (optional). First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Pick a picture for your child'**
  String get onbAvatarTitle;

  /// Avatar hint. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Your child can choose or change it later.'**
  String get onbAvatarHelp;

  /// Avatar option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Fox'**
  String get avatarFox;

  /// Avatar option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Owl'**
  String get avatarOwl;

  /// Avatar option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Panda'**
  String get avatarPanda;

  /// Avatar option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Robot'**
  String get avatarRobot;

  /// Avatar option. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get avatarStar;

  /// Review title. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Check your answers'**
  String get onbReviewTitle;

  /// Edit an answer from the review screen. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get onbReviewEdit;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Your phone'**
  String get onbReviewPhone;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get onbReviewConsent;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get onbReviewGuardian;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get onbReviewChild;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get onbReviewDob;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get onbReviewArea;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get onbReviewSchooling;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Class'**
  String get onbReviewGrade;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Home languages'**
  String get onbReviewLanguages;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get onbReviewGender;

  /// Review label. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get onbReviewAvatar;

  /// Optional answer left empty. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Not given'**
  String get onbNotGiven;

  /// Yes. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get onbYes;

  /// No. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get onbNo;

  /// Consent line on the review screen. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Terms: {terms}. Voice: {audio}. Video: {video}. Teacher: {teacher}.'**
  String onbConsentSummary(
    String terms,
    String audio,
    String video,
    String teacher,
  );

  /// Shown after the server refused some answers. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Some answers need another look.'**
  String get onbSubmitNeedsLook;

  /// Child picker title. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Who is playing?'**
  String get pickerTitle;

  /// Opens the sibling flow. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Add a child'**
  String get pickerAddChild;

  /// No description provided for @pickerResumeChild.
  ///
  /// In en, this message translates to:
  /// **'Resume adding a child'**
  String get pickerResumeChild;

  /// No description provided for @onbDraftRestored.
  ///
  /// In en, this message translates to:
  /// **'Resumed your saved setup draft.'**
  String get onbDraftRestored;

  /// No description provided for @onbDiscardDraft.
  ///
  /// In en, this message translates to:
  /// **'Start fresh'**
  String get onbDiscardDraft;

  /// No description provided for @onbReloadOptions.
  ///
  /// In en, this message translates to:
  /// **'Reload options'**
  String get onbReloadOptions;

  /// No description provided for @editProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileTitle;

  /// No description provided for @editProfileButton.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileButton;

  /// No description provided for @editProfileSave.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get editProfileSave;

  /// No description provided for @editProfileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile updated.'**
  String get editProfileSaved;

  /// No description provided for @editConsentSection.
  ///
  /// In en, this message translates to:
  /// **'Update permissions'**
  String get editConsentSection;

  /// No description provided for @editConsentHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn on only if you want to record a new set of permissions.'**
  String get editConsentHelp;

  /// No description provided for @accessChangedError.
  ///
  /// In en, this message translates to:
  /// **'Your access to this child has changed. Return to the child list to refresh.'**
  String get accessChangedError;

  /// No description provided for @accessRoleError.
  ///
  /// In en, this message translates to:
  /// **'This account can\'t open the child list. Sign out or check your account role.'**
  String get accessRoleError;

  /// No description provided for @returnToChildren.
  ///
  /// In en, this message translates to:
  /// **'Back to child list'**
  String get returnToChildren;

  /// Age band on a child card. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Age {from} to {to}'**
  String ageBand(String from, String to);

  /// Placeholder home for a child. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'{name} is playing'**
  String homePlaying(String name);

  /// Back to the child picker. First draft; needs native review.
  ///
  /// In en, this message translates to:
  /// **'Change child'**
  String get homeChangeChild;

  /// No description provided for @dashboardRoleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'We couldn’t confirm your account. Connect and try again.'**
  String get dashboardRoleUnavailable;

  /// No description provided for @dashboardTeacher.
  ///
  /// In en, this message translates to:
  /// **'Teacher'**
  String get dashboardTeacher;

  /// No description provided for @dashboardTherapist.
  ///
  /// In en, this message translates to:
  /// **'Therapist'**
  String get dashboardTherapist;

  /// No description provided for @dashboardAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get dashboardAdmin;

  /// No description provided for @dashboardAdminLanding.
  ///
  /// In en, this message translates to:
  /// **'You’re signed in to Safar as an administrator.'**
  String get dashboardAdminLanding;

  /// No description provided for @dashboardAccessChanged.
  ///
  /// In en, this message translates to:
  /// **'Access has changed. Refresh to see what is available.'**
  String get dashboardAccessChanged;

  /// No description provided for @dashboardNoChildren.
  ///
  /// In en, this message translates to:
  /// **'No children are shared with you yet.'**
  String get dashboardNoChildren;

  /// No description provided for @dashboardRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get dashboardRefresh;

  /// No description provided for @dashboardLastOpened.
  ///
  /// In en, this message translates to:
  /// **'Last opened'**
  String get dashboardLastOpened;

  /// No description provided for @dashboardAssignments.
  ///
  /// In en, this message translates to:
  /// **'Assigned practice'**
  String get dashboardAssignments;

  /// No description provided for @dashboardReview.
  ///
  /// In en, this message translates to:
  /// **'Practice review'**
  String get dashboardReview;

  /// No description provided for @dashboardAssign.
  ///
  /// In en, this message translates to:
  /// **'Assign a game'**
  String get dashboardAssign;

  /// No description provided for @dashboardNoAssignments.
  ///
  /// In en, this message translates to:
  /// **'No games assigned yet.'**
  String get dashboardNoAssignments;

  /// No description provided for @dashboardAssigned.
  ///
  /// In en, this message translates to:
  /// **'Ready to play'**
  String get dashboardAssigned;

  /// No description provided for @dashboardGame.
  ///
  /// In en, this message translates to:
  /// **'Game'**
  String get dashboardGame;

  /// No description provided for @dashboardDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get dashboardDueDate;

  /// No description provided for @dashboardDueOptional.
  ///
  /// In en, this message translates to:
  /// **'Add a due date (optional)'**
  String get dashboardDueOptional;

  /// No description provided for @dashboardClearDate.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get dashboardClearDate;

  /// No description provided for @dashboardCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dashboardCancel;

  /// No description provided for @dashboardBaseline.
  ///
  /// In en, this message translates to:
  /// **'Starting point'**
  String get dashboardBaseline;

  /// No description provided for @dashboardLatestRecheck.
  ///
  /// In en, this message translates to:
  /// **'Latest check-in'**
  String get dashboardLatestRecheck;

  /// No description provided for @dashboardNoScores.
  ///
  /// In en, this message translates to:
  /// **'No scores are available for this check-in.'**
  String get dashboardNoScores;

  /// No description provided for @dashboardNoRecheck.
  ///
  /// In en, this message translates to:
  /// **'There hasn’t been a follow-up check-in yet.'**
  String get dashboardNoRecheck;

  /// No description provided for @dashboardOverride.
  ///
  /// In en, this message translates to:
  /// **'Update practice plan'**
  String get dashboardOverride;

  /// No description provided for @dashboardPlanHistory.
  ///
  /// In en, this message translates to:
  /// **'Plan history'**
  String get dashboardPlanHistory;

  /// No description provided for @dashboardPlanVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String dashboardPlanVersion(int version);

  /// No description provided for @dashboardWeightsHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a share for each area you want to include. The percentages must add up to 100.'**
  String get dashboardWeightsHint;

  /// No description provided for @dashboardReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for the change'**
  String get dashboardReason;

  /// No description provided for @dashboardReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a reason before saving.'**
  String get dashboardReasonRequired;

  /// No description provided for @dashboardSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get dashboardSave;

  /// No description provided for @dashboardSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get dashboardSharing;

  /// No description provided for @dashboardGrant.
  ///
  /// In en, this message translates to:
  /// **'Share access'**
  String get dashboardGrant;

  /// No description provided for @dashboardNoShares.
  ///
  /// In en, this message translates to:
  /// **'No staff access has been shared yet.'**
  String get dashboardNoShares;

  /// No description provided for @dashboardRevoke.
  ///
  /// In en, this message translates to:
  /// **'Remove access'**
  String get dashboardRevoke;

  /// No description provided for @dashboardRevokeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this person’s access to this child?'**
  String get dashboardRevokeConfirm;

  /// No description provided for @dashboardRestoreConfirm.
  ///
  /// In en, this message translates to:
  /// **'Give this person access to this child again?'**
  String get dashboardRestoreConfirm;

  /// No description provided for @dashboardRevoked.
  ///
  /// In en, this message translates to:
  /// **'Access removed'**
  String get dashboardRevoked;

  /// No description provided for @dashboardAccessOn.
  ///
  /// In en, this message translates to:
  /// **'Access active'**
  String get dashboardAccessOn;

  /// No description provided for @dashboardAccessPaused.
  ///
  /// In en, this message translates to:
  /// **'Access unavailable'**
  String get dashboardAccessPaused;

  /// No description provided for @dashboardStaffPhone.
  ///
  /// In en, this message translates to:
  /// **'Staff member’s registered phone'**
  String get dashboardStaffPhone;

  /// No description provided for @dashboardStaffNotFound.
  ///
  /// In en, this message translates to:
  /// **'No active account matches that number and role.'**
  String get dashboardStaffNotFound;

  /// No description provided for @dashboardTeacherConsentOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on teacher sharing in the child’s consent settings first.'**
  String get dashboardTeacherConsentOff;

  /// No description provided for @dashboardSharingConsent.
  ///
  /// In en, this message translates to:
  /// **'Edit consent settings'**
  String get dashboardSharingConsent;

  /// No description provided for @dashboardPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get dashboardPlayNext;

  /// No description provided for @dashboardRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent activities'**
  String get dashboardRecent;

  /// No description provided for @dashboardNoRecent.
  ///
  /// In en, this message translates to:
  /// **'No completed activities to show yet.'**
  String get dashboardNoRecent;

  /// No description provided for @skillAttention.
  ///
  /// In en, this message translates to:
  /// **'Staying focused'**
  String get skillAttention;

  /// No description provided for @skillPause.
  ///
  /// In en, this message translates to:
  /// **'Pausing and waiting'**
  String get skillPause;

  /// No description provided for @skillRemember.
  ///
  /// In en, this message translates to:
  /// **'Remembering steps'**
  String get skillRemember;

  /// No description provided for @skillListen.
  ///
  /// In en, this message translates to:
  /// **'Listening to understand'**
  String get skillListen;

  /// No description provided for @skillRead.
  ///
  /// In en, this message translates to:
  /// **'Reading to understand'**
  String get skillRead;

  /// No description provided for @skillSounds.
  ///
  /// In en, this message translates to:
  /// **'Hearing sound differences'**
  String get skillSounds;

  /// No description provided for @skillFeelings.
  ///
  /// In en, this message translates to:
  /// **'Recognizing feelings'**
  String get skillFeelings;

  /// No description provided for @skillChoices.
  ///
  /// In en, this message translates to:
  /// **'Making choices with others'**
  String get skillChoices;

  /// No description provided for @skillKeepTrying.
  ///
  /// In en, this message translates to:
  /// **'Keeping at a task'**
  String get skillKeepTrying;

  /// No description provided for @skillSpeak.
  ///
  /// In en, this message translates to:
  /// **'Saying sounds'**
  String get skillSpeak;

  /// No description provided for @skillExpress.
  ///
  /// In en, this message translates to:
  /// **'Expressing ideas'**
  String get skillExpress;

  /// No description provided for @skillConversation.
  ///
  /// In en, this message translates to:
  /// **'Taking turns in conversation'**
  String get skillConversation;

  /// No description provided for @copyPatternInstructions.
  ///
  /// In en, this message translates to:
  /// **'Watch the blocks light up one by one. Then tap the same blocks in the same order.'**
  String get copyPatternInstructions;

  /// No description provided for @copyPatternWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch the pattern...'**
  String get copyPatternWatch;

  /// No description provided for @copyPatternTap.
  ///
  /// In en, this message translates to:
  /// **'Your turn! Tap the blocks in order.'**
  String get copyPatternTap;

  /// No description provided for @copyPatternRound.
  ///
  /// In en, this message translates to:
  /// **'Pattern {current} of {total}'**
  String copyPatternRound(int current, int total);

  /// No description provided for @copyPatternProgress.
  ///
  /// In en, this message translates to:
  /// **'Tapped {tapped} of {total}'**
  String copyPatternProgress(int tapped, int total);

  /// No description provided for @copyPatternBlockLabel.
  ///
  /// In en, this message translates to:
  /// **'Block {number}'**
  String copyPatternBlockLabel(int number);

  /// No description provided for @teacherClassesTitle.
  ///
  /// In en, this message translates to:
  /// **'Classes'**
  String get teacherClassesTitle;

  /// No description provided for @teacherSharedLearnersTitle.
  ///
  /// In en, this message translates to:
  /// **'Shared learners'**
  String get teacherSharedLearnersTitle;

  /// No description provided for @teacherCreateClass.
  ///
  /// In en, this message translates to:
  /// **'Create class'**
  String get teacherCreateClass;

  /// No description provided for @teacherClassNameHint.
  ///
  /// In en, this message translates to:
  /// **'Class name (e.g., Grade 2 Morning)'**
  String get teacherClassNameHint;

  /// No description provided for @teacherClassNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please write a class name.'**
  String get teacherClassNameRequired;

  /// No description provided for @teacherNoClasses.
  ///
  /// In en, this message translates to:
  /// **'No classes yet. Create a class to group learners and assign games together.'**
  String get teacherNoClasses;

  /// No description provided for @teacherClassEligibleCount.
  ///
  /// In en, this message translates to:
  /// **'Active learners: {count}'**
  String teacherClassEligibleCount(int count);

  /// No description provided for @teacherClassUnavailableCount.
  ///
  /// In en, this message translates to:
  /// **'Unavailable: {count}'**
  String teacherClassUnavailableCount(int count);

  /// No description provided for @teacherAddLearner.
  ///
  /// In en, this message translates to:
  /// **'Add learner'**
  String get teacherAddLearner;

  /// No description provided for @teacherNoMoreLearners.
  ///
  /// In en, this message translates to:
  /// **'All shared learners are already in this class.'**
  String get teacherNoMoreLearners;

  /// No description provided for @teacherAssignToClass.
  ///
  /// In en, this message translates to:
  /// **'Assign to class'**
  String get teacherAssignToClass;

  /// No description provided for @teacherSelectLearners.
  ///
  /// In en, this message translates to:
  /// **'Choose learners'**
  String get teacherSelectLearners;

  /// No description provided for @teacherSelectOneLearner.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one learner.'**
  String get teacherSelectOneLearner;

  /// No description provided for @teacherClassNoLearners.
  ///
  /// In en, this message translates to:
  /// **'No learners in this class yet. Add learners who are shared with you.'**
  String get teacherClassNoLearners;

  /// No description provided for @teacherLearnerUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Learner access unavailable'**
  String get teacherLearnerUnavailableTitle;

  /// No description provided for @teacherLearnerUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Sharing for this learner was paused or removed. Private details are not shown.'**
  String get teacherLearnerUnavailableBody;

  /// No description provided for @teacherRemoveFromClass.
  ///
  /// In en, this message translates to:
  /// **'Remove from class'**
  String get teacherRemoveFromClass;

  /// No description provided for @teacherRemoveLearnerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this learner from the class?'**
  String get teacherRemoveLearnerConfirm;

  /// No description provided for @teacherAssignedSummary.
  ///
  /// In en, this message translates to:
  /// **'Assignments saved: {count}'**
  String teacherAssignedSummary(int count);

  /// No description provided for @teacherAssignedAlreadySent.
  ///
  /// In en, this message translates to:
  /// **'This group assignment was already saved.'**
  String get teacherAssignedAlreadySent;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Learning history'**
  String get historyTitle;

  /// No description provided for @historyLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading learning history...'**
  String get historyLoading;

  /// No description provided for @historyFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get historyFilterAll;

  /// No description provided for @historyFilter7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get historyFilter7Days;

  /// No description provided for @historyFilter30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get historyFilter30Days;

  /// No description provided for @historyEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'No activities recorded yet. Completed, skipped, and assigned games will appear here.'**
  String get historyEmptyAll;

  /// No description provided for @historyEmptyRange.
  ///
  /// In en, this message translates to:
  /// **'No activities recorded in this time range. Try a wider time filter.'**
  String get historyEmptyRange;

  /// No description provided for @historyCompletedDaysList.
  ///
  /// In en, this message translates to:
  /// **'Completed Week 1 days: {days}'**
  String historyCompletedDaysList(String days);

  /// No description provided for @historyNextHeading.
  ///
  /// In en, this message translates to:
  /// **'What to practise next'**
  String get historyNextHeading;

  /// No description provided for @historyNextAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned by teacher: {games}'**
  String historyNextAssigned(String games);

  /// No description provided for @historyNextPlanFocus.
  ///
  /// In en, this message translates to:
  /// **'Current focus areas: {areas}'**
  String historyNextPlanFocus(String areas);

  /// No description provided for @historyBaselineRecorded.
  ///
  /// In en, this message translates to:
  /// **'Starting point saved from Week 1. Future check-ins compare progress only to your child’s own starting point.'**
  String get historyBaselineRecorded;

  /// No description provided for @historyBaselineRecheckNote.
  ///
  /// In en, this message translates to:
  /// **'Compared with your child’s own starting point, {steady} of {total} areas are steady or growing.'**
  String historyBaselineRecheckNote(int steady, int total);

  /// No description provided for @historyCategoryWeek1.
  ///
  /// In en, this message translates to:
  /// **'Week 1'**
  String get historyCategoryWeek1;

  /// No description provided for @historyCategoryWeek1Day.
  ///
  /// In en, this message translates to:
  /// **'Week 1 · Day {day}'**
  String historyCategoryWeek1Day(int day);

  /// No description provided for @historyCategoryAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned practice'**
  String get historyCategoryAssigned;

  /// No description provided for @historyCategoryPractice.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get historyCategoryPractice;

  /// No description provided for @historyCategoryRecheck.
  ///
  /// In en, this message translates to:
  /// **'Check-in {number}'**
  String historyCategoryRecheck(int number);

  /// No description provided for @historyStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get historyStatusCompleted;

  /// No description provided for @historyStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get historyStatusSkipped;

  /// No description provided for @historyStatusStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped early'**
  String get historyStatusStopped;

  /// No description provided for @historyStatusAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned'**
  String get historyStatusAssigned;

  /// No description provided for @historyDescStars.
  ///
  /// In en, this message translates to:
  /// **'Practised staying focused and pausing before tapping.'**
  String get historyDescStars;

  /// No description provided for @historyDescPond.
  ///
  /// In en, this message translates to:
  /// **'Practised watching calmly and noticing targets.'**
  String get historyDescPond;

  /// No description provided for @historyDescWhichWord.
  ///
  /// In en, this message translates to:
  /// **'Practised listening closely to similar-sounding words.'**
  String get historyDescWhichWord;

  /// No description provided for @historyDescCopyPattern.
  ///
  /// In en, this message translates to:
  /// **'Practised remembering and repeating a sequence of blocks.'**
  String get historyDescCopyPattern;

  /// No description provided for @historyDescSensory.
  ///
  /// In en, this message translates to:
  /// **'Set comfortable sound, colour, and pace preferences.'**
  String get historyDescSensory;

  /// No description provided for @historyDescDefault.
  ///
  /// In en, this message translates to:
  /// **'Spent time practising everyday learning skills in Safar.'**
  String get historyDescDefault;

  /// No description provided for @adminTabStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff directory'**
  String get adminTabStaff;

  /// No description provided for @adminTabReviews.
  ///
  /// In en, this message translates to:
  /// **'Review queue'**
  String get adminTabReviews;

  /// No description provided for @adminAddStaff.
  ///
  /// In en, this message translates to:
  /// **'Add staff member'**
  String get adminAddStaff;

  /// No description provided for @adminStaffNameHint.
  ///
  /// In en, this message translates to:
  /// **'Full name (e.g., Demo Teacher Two)'**
  String get adminStaffNameHint;

  /// No description provided for @adminStaffNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name.'**
  String get adminStaffNameRequired;

  /// No description provided for @adminStaffPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Phone number (e.g., +923001234567)'**
  String get adminStaffPhoneHint;

  /// No description provided for @adminStaffPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid phone number.'**
  String get adminStaffPhoneRequired;

  /// No description provided for @adminStaffPhoneExists.
  ///
  /// In en, this message translates to:
  /// **'An account with this phone number already exists.'**
  String get adminStaffPhoneExists;

  /// No description provided for @adminFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get adminFilterAll;

  /// No description provided for @adminFilterActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminFilterActive;

  /// No description provided for @adminFilterDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get adminFilterDeactivated;

  /// No description provided for @adminStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminStatusActive;

  /// No description provided for @adminStatusDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get adminStatusDeactivated;

  /// No description provided for @adminDeactivateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Deactivating this account immediately ends all active sessions and prevents future sign-in.'**
  String get adminDeactivateConfirm;

  /// No description provided for @adminDeactivateReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Reason for deactivation'**
  String get adminDeactivateReasonHint;

  /// No description provided for @adminDeactivateReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a reason before deactivating.'**
  String get adminDeactivateReasonRequired;

  /// No description provided for @adminAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Account audit trail'**
  String get adminAuditTitle;

  /// No description provided for @adminAuditButton.
  ///
  /// In en, this message translates to:
  /// **'Audit trail'**
  String get adminAuditButton;

  /// No description provided for @adminAuditCreated.
  ///
  /// In en, this message translates to:
  /// **'Account created'**
  String get adminAuditCreated;

  /// No description provided for @adminAuditDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Account deactivated'**
  String get adminAuditDeactivated;

  /// No description provided for @adminAuditEmpty.
  ///
  /// In en, this message translates to:
  /// **'No audit entries recorded yet.'**
  String get adminAuditEmpty;

  /// No description provided for @adminLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get adminLoadMore;

  /// No description provided for @adminQueueSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety flags'**
  String get adminQueueSafety;

  /// No description provided for @adminQueueSupport.
  ///
  /// In en, this message translates to:
  /// **'Support signals'**
  String get adminQueueSupport;

  /// No description provided for @adminStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get adminStatusOpen;

  /// No description provided for @adminStatusReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get adminStatusReviewed;

  /// No description provided for @adminStatusReferred.
  ///
  /// In en, this message translates to:
  /// **'Referred'**
  String get adminStatusReferred;

  /// No description provided for @adminStatusDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed'**
  String get adminStatusDismissed;

  /// No description provided for @adminStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get adminStatusPending;

  /// No description provided for @adminStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get adminStatusConfirmed;

  /// No description provided for @adminNoReviewItems.
  ///
  /// In en, this message translates to:
  /// **'No items in this review queue right now.'**
  String get adminNoReviewItems;

  /// No description provided for @adminReviewActionTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm review action'**
  String get adminReviewActionTitle;

  /// No description provided for @adminReviewNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Optional review note'**
  String get adminReviewNoteHint;

  /// No description provided for @adminReviewMarkReviewed.
  ///
  /// In en, this message translates to:
  /// **'Mark reviewed'**
  String get adminReviewMarkReviewed;

  /// No description provided for @adminReviewMarkReferred.
  ///
  /// In en, this message translates to:
  /// **'Mark referred'**
  String get adminReviewMarkReferred;

  /// No description provided for @adminReviewMarkDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get adminReviewMarkDismissed;

  /// No description provided for @adminReviewConfirmSignal.
  ///
  /// In en, this message translates to:
  /// **'Confirm signal'**
  String get adminReviewConfirmSignal;

  /// No description provided for @adminReviewSignalPrompt.
  ///
  /// In en, this message translates to:
  /// **'Update this support signal’s status? This review is recorded with your admin account.'**
  String get adminReviewSignalPrompt;

  /// No description provided for @adminChildRef.
  ///
  /// In en, this message translates to:
  /// **'Child ID: {id}'**
  String adminChildRef(String id);

  /// No description provided for @adminTabAudit.
  ///
  /// In en, this message translates to:
  /// **'Access history'**
  String get adminTabAudit;

  /// No description provided for @adminTabContent.
  ///
  /// In en, this message translates to:
  /// **'Content review'**
  String get adminTabContent;

  /// No description provided for @auditStaffId.
  ///
  /// In en, this message translates to:
  /// **'Staff ID'**
  String get auditStaffId;

  /// No description provided for @auditApply.
  ///
  /// In en, this message translates to:
  /// **'Apply filters'**
  String get auditApply;

  /// No description provided for @auditActionGrant.
  ///
  /// In en, this message translates to:
  /// **'Access granted'**
  String get auditActionGrant;

  /// No description provided for @auditActionRevoke.
  ///
  /// In en, this message translates to:
  /// **'Access revoked'**
  String get auditActionRevoke;

  /// No description provided for @auditActionStaffCreated.
  ///
  /// In en, this message translates to:
  /// **'Staff created'**
  String get auditActionStaffCreated;

  /// No description provided for @auditActionStaffDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Staff deactivated'**
  String get auditActionStaffDeactivated;

  /// No description provided for @auditActionChildAccess.
  ///
  /// In en, this message translates to:
  /// **'Child access'**
  String get auditActionChildAccess;

  /// No description provided for @auditOutcomeGranted.
  ///
  /// In en, this message translates to:
  /// **'Granted'**
  String get auditOutcomeGranted;

  /// No description provided for @auditOutcomeDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get auditOutcomeDenied;

  /// No description provided for @auditOutcomeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get auditOutcomeRecorded;

  /// No description provided for @auditFilterFromDate.
  ///
  /// In en, this message translates to:
  /// **'From date'**
  String get auditFilterFromDate;

  /// No description provided for @auditFilterToDate.
  ///
  /// In en, this message translates to:
  /// **'To date'**
  String get auditFilterToDate;

  /// No description provided for @auditClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get auditClearFilters;

  /// No description provided for @auditNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No audit events match these filters.'**
  String get auditNoEvents;

  /// No description provided for @auditDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit event details'**
  String get auditDetailTitle;

  /// No description provided for @auditActorLabel.
  ///
  /// In en, this message translates to:
  /// **'Actor: {name}'**
  String auditActorLabel(String name);

  /// No description provided for @auditTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Target: {name}'**
  String auditTargetLabel(String name);

  /// No description provided for @contentNewDraft.
  ///
  /// In en, this message translates to:
  /// **'New draft version'**
  String get contentNewDraft;

  /// No description provided for @contentVersionHint.
  ///
  /// In en, this message translates to:
  /// **'Version (e.g., 2026.12.2)'**
  String get contentVersionHint;

  /// No description provided for @contentVersionRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a version like 2026.12.2.'**
  String get contentVersionRequired;

  /// No description provided for @contentVersionExists.
  ///
  /// In en, this message translates to:
  /// **'This content version already exists for the activity.'**
  String get contentVersionExists;

  /// No description provided for @contentStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get contentStatusDraft;

  /// No description provided for @contentStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get contentStatusApproved;

  /// No description provided for @contentStatusPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get contentStatusPublished;

  /// No description provided for @contentSourceBuiltin.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get contentSourceBuiltin;

  /// No description provided for @contentLocalesReady.
  ///
  /// In en, this message translates to:
  /// **'Approved locales ready'**
  String get contentLocalesReady;

  /// No description provided for @contentLocalesMissing.
  ///
  /// In en, this message translates to:
  /// **'Approved locales missing'**
  String get contentLocalesMissing;

  /// No description provided for @contentAssetsReady.
  ///
  /// In en, this message translates to:
  /// **'Assets ready'**
  String get contentAssetsReady;

  /// No description provided for @contentAssetsMissing.
  ///
  /// In en, this message translates to:
  /// **'Assets missing'**
  String get contentAssetsMissing;

  /// No description provided for @contentApproveButton.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get contentApproveButton;

  /// No description provided for @contentApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve content draft'**
  String get contentApproveTitle;

  /// No description provided for @contentApproveNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Approval review note'**
  String get contentApproveNoteHint;

  /// No description provided for @contentApproveNoteRequired.
  ///
  /// In en, this message translates to:
  /// **'Write an approval note before saving.'**
  String get contentApproveNoteRequired;

  /// No description provided for @contentPublishButton.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get contentPublishButton;

  /// No description provided for @contentPublishTitle.
  ///
  /// In en, this message translates to:
  /// **'Publish content version'**
  String get contentPublishTitle;

  /// No description provided for @contentPublishConfirm.
  ///
  /// In en, this message translates to:
  /// **'Publish this approved version? New runs will use it, while active runs continue on their original version.'**
  String get contentPublishConfirm;

  /// No description provided for @contentNoVersions.
  ///
  /// In en, this message translates to:
  /// **'No content versions match this filter.'**
  String get contentNoVersions;

  /// No description provided for @calendarCancelled.
  ///
  /// In en, this message translates to:
  /// **'This assignment was cancelled and cannot be changed.'**
  String get calendarCancelled;

  /// No description provided for @calendarCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed assignments cannot be changed.'**
  String get calendarCompleted;

  /// No description provided for @calendarRevoked.
  ///
  /// In en, this message translates to:
  /// **'Teacher access to this child has been revoked.'**
  String get calendarRevoked;

  /// No description provided for @teacherCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Calendar & follow-ups'**
  String get teacherCalendarTitle;

  /// No description provided for @teacherCoverageTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice coverage'**
  String get teacherCoverageTitle;

  /// No description provided for @teacherBucketUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get teacherBucketUpcoming;

  /// No description provided for @teacherBucketPastDue.
  ///
  /// In en, this message translates to:
  /// **'Past due'**
  String get teacherBucketPastDue;

  /// No description provided for @teacherBucketCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get teacherBucketCompleted;

  /// No description provided for @teacherBucketCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get teacherBucketCancelled;

  /// No description provided for @teacherNoAssignmentsInBucket.
  ///
  /// In en, this message translates to:
  /// **'No assignments in this view right now.'**
  String get teacherNoAssignmentsInBucket;

  /// No description provided for @teacherRescheduleButton.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get teacherRescheduleButton;

  /// No description provided for @teacherRescheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Update due date'**
  String get teacherRescheduleTitle;

  /// No description provided for @teacherRescheduleNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Optional note for this change'**
  String get teacherRescheduleNoteHint;

  /// No description provided for @teacherCancelAssignmentButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get teacherCancelAssignmentButton;

  /// No description provided for @teacherCancelAssignmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel practice assignment'**
  String get teacherCancelAssignmentTitle;

  /// No description provided for @teacherCancelAssignmentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel this pending assignment? It will leave the child’s active list while keeping history and Week 1 intact.'**
  String get teacherCancelAssignmentConfirm;

  /// No description provided for @teacherClearDueDate.
  ///
  /// In en, this message translates to:
  /// **'Remove due date'**
  String get teacherClearDueDate;

  /// No description provided for @teacherAssignmentHistoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 update recorded} other{{count} updates recorded}}'**
  String teacherAssignmentHistoryCount(int count);

  /// No description provided for @teacherCoverageProgress.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {assigned} completed'**
  String teacherCoverageProgress(int completed, int assigned);

  /// No description provided for @teacherCoveragePendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String teacherCoveragePendingCount(int count);

  /// No description provided for @teacherCoveragePastDueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} past due'**
  String teacherCoveragePastDueCount(int count);

  /// No description provided for @teacherCoverageAllClasses.
  ///
  /// In en, this message translates to:
  /// **'All classes'**
  String get teacherCoverageAllClasses;

  /// No description provided for @teacherCoverageAllGames.
  ///
  /// In en, this message translates to:
  /// **'All games'**
  String get teacherCoverageAllGames;

  /// No description provided for @teacherCoverageByGame.
  ///
  /// In en, this message translates to:
  /// **'By game'**
  String get teacherCoverageByGame;

  /// No description provided for @teacherCoverageFollowUps.
  ///
  /// In en, this message translates to:
  /// **'Needs follow-up'**
  String get teacherCoverageFollowUps;

  /// No description provided for @teacherCoverageNoData.
  ///
  /// In en, this message translates to:
  /// **'No eligible assignments match these filters.'**
  String get teacherCoverageNoData;

  /// No description provided for @teacherCoverageAllCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'No pending follow-ups for these filters.'**
  String get teacherCoverageAllCaughtUp;

  /// No description provided for @therapistTabReview.
  ///
  /// In en, this message translates to:
  /// **'Progress & plan'**
  String get therapistTabReview;

  /// No description provided for @therapistTabGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals & follow-ups'**
  String get therapistTabGoals;

  /// No description provided for @therapistTabNotes.
  ///
  /// In en, this message translates to:
  /// **'Practice notes'**
  String get therapistTabNotes;

  /// No description provided for @therapistAddGoal.
  ///
  /// In en, this message translates to:
  /// **'Add learning goal'**
  String get therapistAddGoal;

  /// No description provided for @therapistGoalTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Learning goal (e.g., Practise calm listening twice a week)'**
  String get therapistGoalTitleHint;

  /// No description provided for @therapistGoalTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a learning goal before saving.'**
  String get therapistGoalTitleRequired;

  /// No description provided for @therapistGoalSuggestedGame.
  ///
  /// In en, this message translates to:
  /// **'Suggested practice game (optional)'**
  String get therapistGoalSuggestedGame;

  /// No description provided for @therapistGoalNoGame.
  ///
  /// In en, this message translates to:
  /// **'No specific game'**
  String get therapistGoalNoGame;

  /// No description provided for @therapistGoalFollowUpOptional.
  ///
  /// In en, this message translates to:
  /// **'Add follow-up date (optional)'**
  String get therapistGoalFollowUpOptional;

  /// No description provided for @therapistGoalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Optional note'**
  String get therapistGoalNoteHint;

  /// No description provided for @therapistGoalFollowUpLabel.
  ///
  /// In en, this message translates to:
  /// **'Follow-up: {date}'**
  String therapistGoalFollowUpLabel(String date);

  /// No description provided for @therapistGoalDue.
  ///
  /// In en, this message translates to:
  /// **'Follow-up due'**
  String get therapistGoalDue;

  /// No description provided for @therapistGoalUpdatedBy.
  ///
  /// In en, this message translates to:
  /// **'Updated by {name}'**
  String therapistGoalUpdatedBy(String name);

  /// No description provided for @therapistGoalMarkReviewed.
  ///
  /// In en, this message translates to:
  /// **'Mark reviewed'**
  String get therapistGoalMarkReviewed;

  /// No description provided for @therapistGoalReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen goal'**
  String get therapistGoalReopen;

  /// No description provided for @therapistGoalHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Goal history'**
  String get therapistGoalHistoryTitle;

  /// No description provided for @therapistGoalHistoryButton.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get therapistGoalHistoryButton;

  /// No description provided for @therapistGoalNoItems.
  ///
  /// In en, this message translates to:
  /// **'No practice goals in this view yet.'**
  String get therapistGoalNoItems;

  /// No description provided for @therapistGoalActionCreated.
  ///
  /// In en, this message translates to:
  /// **'Goal created'**
  String get therapistGoalActionCreated;

  /// No description provided for @therapistGoalActionUpdated.
  ///
  /// In en, this message translates to:
  /// **'Goal updated'**
  String get therapistGoalActionUpdated;

  /// No description provided for @therapistGoalActionReviewed.
  ///
  /// In en, this message translates to:
  /// **'Marked reviewed'**
  String get therapistGoalActionReviewed;

  /// No description provided for @therapistGoalActionReopened.
  ///
  /// In en, this message translates to:
  /// **'Goal reopened'**
  String get therapistGoalActionReopened;

  /// No description provided for @therapistNewNote.
  ///
  /// In en, this message translates to:
  /// **'New practice note'**
  String get therapistNewNote;

  /// No description provided for @therapistEditDraft.
  ///
  /// In en, this message translates to:
  /// **'Edit draft'**
  String get therapistEditDraft;

  /// No description provided for @therapistNoteStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft (private)'**
  String get therapistNoteStatusDraft;

  /// No description provided for @therapistNoteStatusShared.
  ///
  /// In en, this message translates to:
  /// **'Shared with guardian'**
  String get therapistNoteStatusShared;

  /// No description provided for @therapistNoteFilterDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get therapistNoteFilterDrafts;

  /// No description provided for @therapistNoteFilterShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get therapistNoteFilterShared;

  /// No description provided for @therapistNoteActivityOptional.
  ///
  /// In en, this message translates to:
  /// **'Related activity (optional)'**
  String get therapistNoteActivityOptional;

  /// No description provided for @therapistNoteWhatHelpedLabel.
  ///
  /// In en, this message translates to:
  /// **'What helped'**
  String get therapistNoteWhatHelpedLabel;

  /// No description provided for @therapistNoteWhatHelpedHint.
  ///
  /// In en, this message translates to:
  /// **'Describe what helped the child during practice'**
  String get therapistNoteWhatHelpedHint;

  /// No description provided for @therapistNoteTryNextLabel.
  ///
  /// In en, this message translates to:
  /// **'What to try next'**
  String get therapistNoteTryNextLabel;

  /// No description provided for @therapistNoteTryNextHint.
  ///
  /// In en, this message translates to:
  /// **'Suggest a simple, encouraging next step at home'**
  String get therapistNoteTryNextHint;

  /// No description provided for @therapistNoteFieldsRequired.
  ///
  /// In en, this message translates to:
  /// **'Fill in both What helped and What to try next.'**
  String get therapistNoteFieldsRequired;

  /// No description provided for @therapistNotePreviewShare.
  ///
  /// In en, this message translates to:
  /// **'Preview & share'**
  String get therapistNotePreviewShare;

  /// No description provided for @therapistNotePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Guardian preview'**
  String get therapistNotePreviewTitle;

  /// No description provided for @therapistNotePreviewIntro.
  ///
  /// In en, this message translates to:
  /// **'This is exactly how the child’s guardian will see this note in Learning history. Once shared, it cannot be edited.'**
  String get therapistNotePreviewIntro;

  /// No description provided for @therapistNoteConfirmShare.
  ///
  /// In en, this message translates to:
  /// **'Share with guardian'**
  String get therapistNoteConfirmShare;

  /// No description provided for @therapistNoteNoItems.
  ///
  /// In en, this message translates to:
  /// **'No practice notes in this view yet.'**
  String get therapistNoteNoItems;

  /// No description provided for @guardianSharedNotesHeading.
  ///
  /// In en, this message translates to:
  /// **'Notes from your care team'**
  String get guardianSharedNotesHeading;

  /// No description provided for @guardianSharedNoteBy.
  ///
  /// In en, this message translates to:
  /// **'Shared by {name} · {date}'**
  String guardianSharedNoteBy(String name, String date);

  /// No description provided for @audioConsentOffNotice.
  ///
  /// In en, this message translates to:
  /// **'Voice recordings are turned off for this child. You can skip this step and keep playing everything else.'**
  String get audioConsentOffNotice;

  /// No description provided for @audioMicDeniedNotice.
  ///
  /// In en, this message translates to:
  /// **'Microphone access is turned off right now. You can skip this step anytime.'**
  String get audioMicDeniedNotice;

  /// No description provided for @audioMicUnavailableNotice.
  ///
  /// In en, this message translates to:
  /// **'A microphone is not available on this device. You can skip this step anytime.'**
  String get audioMicUnavailableNotice;

  /// No description provided for @audioRecordStart.
  ///
  /// In en, this message translates to:
  /// **'Start recording'**
  String get audioRecordStart;

  /// No description provided for @audioRecordStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get audioRecordStop;

  /// No description provided for @audioRecordingInProgress.
  ///
  /// In en, this message translates to:
  /// **'Listening... tap Stop when done.'**
  String get audioRecordingInProgress;

  /// No description provided for @audioPlayBack.
  ///
  /// In en, this message translates to:
  /// **'Listen back'**
  String get audioPlayBack;

  /// No description provided for @audioStopPlayback.
  ///
  /// In en, this message translates to:
  /// **'Stop playback'**
  String get audioStopPlayback;

  /// No description provided for @audioRecordAgain.
  ///
  /// In en, this message translates to:
  /// **'Record again'**
  String get audioRecordAgain;

  /// No description provided for @audioSaveUpload.
  ///
  /// In en, this message translates to:
  /// **'Save recording'**
  String get audioSaveUpload;

  /// No description provided for @devAccounts.
  ///
  /// In en, this message translates to:
  /// **'Development accounts'**
  String get devAccounts;

  /// No description provided for @devAccountGuardian.
  ///
  /// In en, this message translates to:
  /// **'Guardian'**
  String get devAccountGuardian;

  /// No description provided for @devAccountTeacher.
  ///
  /// In en, this message translates to:
  /// **'Teacher'**
  String get devAccountTeacher;

  /// No description provided for @devAccountTherapist.
  ///
  /// In en, this message translates to:
  /// **'Therapist'**
  String get devAccountTherapist;

  /// No description provided for @devAccountAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get devAccountAdmin;

  /// No description provided for @audioConsentCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t check audio consent. Try again or skip this step.'**
  String get audioConsentCheckFailed;

  /// No description provided for @audioRecordingFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t record audio. Please try again.'**
  String get audioRecordingFailed;

  /// No description provided for @audioPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t play the recording. You can still save it or record again.'**
  String get audioPlaybackFailed;

  /// No description provided for @audioPreparingUpload.
  ///
  /// In en, this message translates to:
  /// **'Preparing upload…'**
  String get audioPreparingUpload;

  /// No description provided for @audioUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading recording…'**
  String get audioUploading;

  /// No description provided for @audioAttaching.
  ///
  /// In en, this message translates to:
  /// **'Attaching recording…'**
  String get audioAttaching;

  /// No description provided for @audioPrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t prepare the upload. Please try again.'**
  String get audioPrepareFailed;

  /// No description provided for @audioUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t upload the recording. Please try again.'**
  String get audioUploadFailed;

  /// No description provided for @audioAttachFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t attach the recording. Please try again.'**
  String get audioAttachFailed;

  /// No description provided for @audioCopyStorageKey.
  ///
  /// In en, this message translates to:
  /// **'Copy storage key'**
  String get audioCopyStorageKey;

  /// No description provided for @audioStorageKeyCopied.
  ///
  /// In en, this message translates to:
  /// **'Storage key copied.'**
  String get audioStorageKeyCopied;

  /// No description provided for @audioStorageKeyCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t copy the storage key. You can select and copy it manually.'**
  String get audioStorageKeyCopyFailed;

  /// No description provided for @audioUploadSaved.
  ///
  /// In en, this message translates to:
  /// **'Recording saved safely.'**
  String get audioUploadSaved;

  /// No description provided for @audioUploadRetry.
  ///
  /// In en, this message translates to:
  /// **'Try upload again'**
  String get audioUploadRetry;

  /// No description provided for @audioSkipNeutral.
  ///
  /// In en, this message translates to:
  /// **'Skip this step'**
  String get audioSkipNeutral;

  /// No description provided for @audioClipReady.
  ///
  /// In en, this message translates to:
  /// **'Clip ready ({seconds} s · 16 kHz WAV)'**
  String audioClipReady(String seconds);

  /// No description provided for @debugVoiceCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Try Speak This Line'**
  String get debugVoiceCheckTitle;

  /// No description provided for @debugVoiceCheckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record a practice line and check its transcript. This leaves Week 1 progress as it is.'**
  String get debugVoiceCheckSubtitle;

  /// No description provided for @debugVoiceCheckPrompt.
  ///
  /// In en, this message translates to:
  /// **'Say a short test phrase aloud (for example: \"The sun is bright today\"), play it back, and save to verify upload.'**
  String get debugVoiceCheckPrompt;

  /// No description provided for @debugVoiceCheckSkipped.
  ///
  /// In en, this message translates to:
  /// **'Step skipped cleanly — no recording was uploaded.'**
  String get debugVoiceCheckSkipped;

  /// No description provided for @speakTextInstruction.
  ///
  /// In en, this message translates to:
  /// **'Read the line aloud when you’re ready.'**
  String get speakTextInstruction;

  /// No description provided for @speakTextPrompt.
  ///
  /// In en, this message translates to:
  /// **'The sun is bright today.'**
  String get speakTextPrompt;

  /// No description provided for @speechTranscriptPending.
  ///
  /// In en, this message translates to:
  /// **'Recording saved. The transcript is pending.'**
  String get speechTranscriptPending;

  /// No description provided for @speechTranscriptUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A transcript is unavailable. The recording can still be reviewed by a therapist.'**
  String get speechTranscriptUnavailable;

  /// No description provided for @speechCheckTranscript.
  ///
  /// In en, this message translates to:
  /// **'Check transcript'**
  String get speechCheckTranscript;

  /// No description provided for @speechReviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Speech review'**
  String get speechReviewsTitle;

  /// No description provided for @speechReviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no recordings available to review.'**
  String get speechReviewsEmpty;

  /// No description provided for @speechPracticeClip.
  ///
  /// In en, this message translates to:
  /// **'Practice recording'**
  String get speechPracticeClip;

  /// No description provided for @speechRate.
  ///
  /// In en, this message translates to:
  /// **'Rate recording'**
  String get speechRate;

  /// No description provided for @speechRatingWhole.
  ///
  /// In en, this message translates to:
  /// **'Whole line heard'**
  String get speechRatingWhole;

  /// No description provided for @speechRatingPart.
  ///
  /// In en, this message translates to:
  /// **'Part of the line heard'**
  String get speechRatingPart;

  /// No description provided for @speechRatingUnable.
  ///
  /// In en, this message translates to:
  /// **'Unable to rate'**
  String get speechRatingUnable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'ur':
      {
        switch (locale.scriptCode) {
          case 'Latn':
            return AppLocalizationsUrLatn();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
