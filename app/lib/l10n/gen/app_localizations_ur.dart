// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Urdu (`ur`).
class AppLocalizationsUr extends AppLocalizations {
  AppLocalizationsUr([String locale = 'ur']) : super(locale);

  @override
  String adminWelcome(String name) {
    return 'خوش آمدید، $name';
  }

  @override
  String get adminDirectory => 'عملے کی فہرست';

  @override
  String get adminCreate => 'عملے کا اکاؤنٹ بنائیں';

  @override
  String get adminReviews => 'جائزوں کا صفحہ';

  @override
  String get adminOverview => 'عملے کا خلاصہ';

  @override
  String get adminTotal => 'کل عملہ';

  @override
  String get adminActiveStaff => 'فعال عملہ';

  @override
  String get adminTeachers => 'اساتذہ';

  @override
  String get adminTherapists => 'تھراپسٹ';

  @override
  String get adminInactiveStaff => 'غیر فعال عملہ';

  @override
  String get adminSearch => 'نام یا موبائل نمبر سے تلاش کریں';

  @override
  String get adminRole => 'کردار';

  @override
  String get adminStatus => 'اکاؤنٹ کی حالت';

  @override
  String get adminAllRoles => 'تمام کردار';

  @override
  String get adminAllStatuses => 'تمام حالتیں';

  @override
  String get adminActive => 'فعال';

  @override
  String get adminInactive => 'غیر فعال';

  @override
  String get adminNoStaff => 'آپ کی تلاش یا فلٹر کے مطابق کوئی رکن نہیں ملا۔';

  @override
  String get adminDirectoryEmpty =>
      'دکھانے کے لیے عملے کا کوئی اکاؤنٹ نہیں ہے۔';

  @override
  String get adminClearFilters => 'فلٹر ہٹائیں';

  @override
  String adminPageRange(int first, int last, int total) {
    return '$total میں سے $first تا $last';
  }

  @override
  String get adminPrevious => 'پچھلا صفحہ';

  @override
  String get adminNext => 'اگلا صفحہ';

  @override
  String get adminStaffMember => 'عملے کا رکن';

  @override
  String get adminActions => 'اقدامات';

  @override
  String get adminDetails => 'اکاؤنٹ کی تفصیل';

  @override
  String get adminDeactivate => 'غیر فعال کریں';

  @override
  String get adminName => 'پورا نام';

  @override
  String get adminNameRequired => 'عملے کے رکن کا پورا نام لکھیں۔';

  @override
  String get adminRoleRequired => 'عملے کا کردار منتخب کریں۔';

  @override
  String get adminSelectRole => 'کردار منتخب کریں';

  @override
  String get adminCreated => 'عملے کا اکاؤنٹ بن گیا ہے۔';

  @override
  String get adminDuplicate => 'اس موبائل نمبر پر پہلے ہی ایک اکاؤنٹ موجود ہے۔';

  @override
  String get adminInvalid => 'تفصیل چیک کر کے دوبارہ کوشش کریں۔';

  @override
  String get adminRestricted =>
      'یہ صفحہ کھولنے کے لیے فعال ایڈمن اکاؤنٹ درکار ہے۔';

  @override
  String get adminMissing => 'عملے کا یہ اکاؤنٹ نہیں ملا۔';

  @override
  String get adminCannotDeactivate =>
      'یہ اکاؤنٹ غیر فعال نہیں کیا جا سکتا۔ آپ کا اپنا اکاؤنٹ اور آخری فعال ایڈمن کا اکاؤنٹ محفوظ ہیں۔';

  @override
  String get adminCreatedAt => 'بنانے کی تاریخ';

  @override
  String get adminDeactivatedAt => 'غیر فعال کرنے کی تاریخ';

  @override
  String get adminDeactivatedBy => 'غیر فعال کرنے والے ایڈمن کی آئی ڈی';

  @override
  String get adminDeactivateReason => 'غیر فعال کرنے کی وجہ';

  @override
  String get adminDeactivateTitle => 'اکاؤنٹ غیر فعال کریں؟';

  @override
  String get adminSessionWarning =>
      'اس رکن کے تمام جاری سیشن فوراً ختم ہو جائیں گے اور وہ دوبارہ سائن اِن نہیں کر سکیں گے۔';

  @override
  String get adminReasonRequired => 'یہ اکاؤنٹ غیر فعال کرنے کی وجہ لکھیں۔';

  @override
  String get adminConfirmDeactivate => 'غیر فعال کرنے کی تصدیق کریں';

  @override
  String get adminDeactivated => 'عملے کا اکاؤنٹ غیر فعال ہو گیا ہے۔';

  @override
  String get adminNoQueues => 'جائزے کے لیے کوئی فہرست دستیاب نہیں';

  @override
  String get adminReviewApproval => 'منظور شدہ فہرستیں یہاں نظر آئیں گی۔';

  @override
  String get adminQueueUpdate =>
      'دستیاب جائزوں کی فہرستیں کھولنے کے لیے سفر اپ ڈیٹ کریں۔';

  @override
  String get loginPhoneLabel => 'موبائل نمبر';

  @override
  String get loginCodeLabel => 'اپنے پیغامات دیکھیں';

  @override
  String get loginCodeField => 'چھ ہندسوں کا کوڈ';

  @override
  String get loginSending => 'کوڈ بھیجا جا رہا ہے…';

  @override
  String get loginChecking => 'کوڈ کی جانچ ہو رہی ہے…';

  @override
  String get loginResend => 'کوڈ دوبارہ بھیجیں';

  @override
  String get loginResent =>
      'نیا کوڈ بھیج دیا گیا ہے۔ تازہ ترین کوڈ استعمال کریں۔';

  @override
  String get onbSaving => 'جوابات محفوظ کیے جا رہے ہیں…';

  @override
  String get gameComplete => 'سرگرمی مکمل ہوئی';

  @override
  String get gameStopped => 'سرگرمی روک دی گئی';

  @override
  String get gamePaused => 'کھیل رکا ہوا ہے';

  @override
  String get gamePause => 'وقفہ';

  @override
  String get wordReplay => 'لفظ دوبارہ سنیں';

  @override
  String get settingsTitle => 'ترتیبات';

  @override
  String get comfortTitle => 'آرام اور رسائی';

  @override
  String get comfortCalmMode => 'پُرسکون رنگ';

  @override
  String get comfortCalmModeHelp => 'ہلکے اور پُرسکون کارڈ رنگ استعمال کریں۔';

  @override
  String get comfortReducedMotion => 'حرکت کم کریں';

  @override
  String get comfortReducedMotionHelp =>
      'اسکرین کی حرکات اور اینیمیشن بند کریں۔';

  @override
  String get comfortLargeText => 'بڑا متن';

  @override
  String get comfortLargeTextHelp => 'تمام اسکرینوں پر تحریر کا سائز بڑا کریں۔';

  @override
  String get comfortSound => 'آواز آن';

  @override
  String get comfortSoundHelp =>
      'سننے والی سرگرمیوں میں بولے گئے الفاظ چلائیں۔';

  @override
  String get comfortSoundMutedNotice =>
      'ترتیبات میں آواز بند ہے۔ لفظ سننے کے لیے آواز آن کریں۔';

  @override
  String get comfortTurnSoundOn => 'آواز آن کریں';

  @override
  String get syncTitle => 'ہم آہنگی';

  @override
  String get syncSending => 'محفوظ سرگرمی بھیجی جا رہی ہے…';

  @override
  String get syncClear => 'اس آلے پر بھیجنے کے لیے کچھ باقی نہیں ہے۔';

  @override
  String get syncHeld =>
      'کچھ سرگرمی بھیجی نہیں جا سکی۔ یہ اب بھی اس آلے پر محفوظ ہے۔';

  @override
  String get syncPending =>
      'سرگرمی اس آلے پر محفوظ ہے اور بھیجے جانے کا انتظار ہے۔';

  @override
  String get syncNow => 'ابھی بھیجیں';

  @override
  String get syncUnavailable =>
      'سفر سرگرمی بھیج نہیں سکا۔ یہ اب بھی اس آلے پر محفوظ ہے۔';

  @override
  String get syncStateSynced => 'ہم آہنگ';

  @override
  String get syncStateSaved => 'آلے پر محفوظ';

  @override
  String get syncStateWaiting => 'ہم وقت سازی کا انتظار';

  @override
  String get syncStateSending => 'بھیجا جا رہا ہے…';

  @override
  String get syncStateFailed => 'ہم آہنگی ناکام';

  @override
  String get syncStateHeld => 'روکا گیا';

  @override
  String syncPendingCount(int count) {
    return '$count محفوظ اندراجات بھیجے جانے کے منتظر ہیں۔';
  }

  @override
  String get syncAllDone => 'تمام محفوظ نتائج ہم آہنگ ہو چکے ہیں۔';

  @override
  String get reconnectAction => 'دوبارہ جڑیں';

  @override
  String get reconnectAndSync => 'دوبارہ جڑیں اور بھیجیں';

  @override
  String get reconnectAndSave => 'دوبارہ جڑیں اور محفوظ کریں';

  @override
  String get reconnectAndStart => 'دوبارہ جڑیں اور شروع کریں';

  @override
  String get offlineSetupSaved =>
      'آپ کے جوابات اس آلے پر محفوظ ہیں۔ سیٹ اپ مکمل کرنے کے لیے انٹرنیٹ سے جڑیں۔';

  @override
  String get offlineStartNeeded =>
      'نئی سرگرمی شروع کرنے کے لیے انٹرنیٹ کنکشن درکار ہے۔ آپ کی پیش رفت محفوظ ہے۔';

  @override
  String get offlineResumeTitle => 'اس آلے پر محفوظ سرگرمی';

  @override
  String offlineResumeBody(String activity) {
    return 'آپ $activity آف لائن جاری رکھ سکتے ہیں۔ دوبارہ جڑنے پر نتائج خودکار بھیج دیے جائیں گے۔';
  }

  @override
  String get offlineResumeButton => 'محفوظ سرگرمی جاری رکھیں';

  @override
  String get todayStartFresh => 'نئے سرے سے شروع کریں';

  @override
  String get loadingLabel => 'لوڈ ہو رہا ہے…';

  @override
  String get todayNext => 'اب اگلی سرگرمی';

  @override
  String get todayStartConflict =>
      'یہ کھیل پہلے سے شروع کی گئی درخواست سے ٹکرا رہا ہے۔ اپنے سرپرست سے مدد لیں۔';

  @override
  String get todayPlan => 'مشق کا منصوبہ';

  @override
  String get pondInstructions =>
      'مچھلی نظر آئے تو دبائیں۔ اگر پتّا نظر آئے تو اگلی تصویر کا انتظار کریں۔';

  @override
  String get pondFish => 'مچھلی';

  @override
  String get pondLeaf => 'پتّا';

  @override
  String get wordInstructions =>
      'انگریزی میں ایک لفظ سنیں، پھر اس سے ملتی ہوئی تصویر دبائیں۔';

  @override
  String get wordListen => 'سنیں';

  @override
  String get wordAudioError =>
      'لفظ سنائی نہیں دے سکا۔ دوبارہ کوشش کے لیے سنیں دبائیں۔';

  @override
  String get wordCat => 'بلی';

  @override
  String get wordBat => 'چمگادڑ';

  @override
  String get wordCoat => 'کوٹ';

  @override
  String get wordGoat => 'بکری';

  @override
  String get wordBear => 'ریچھ';

  @override
  String get wordPear => 'ناشپاتی';

  @override
  String get wordChair => 'کرسی';

  @override
  String get wordHair => 'بال';

  @override
  String get wordLight => 'روشنی';

  @override
  String get wordKite => 'پتنگ';

  @override
  String get viewProgress => 'پیش رفت دیکھیں';

  @override
  String get week1ProgressTitle => 'پہلے ہفتے کی پیش رفت';

  @override
  String get week1NoDays => 'ابھی کوئی دن مکمل نہیں ہوا۔';

  @override
  String week1Day(int day) {
    return 'دن $day';
  }

  @override
  String get week1Complete => 'مکمل';

  @override
  String get week1NotComplete => 'ابھی مکمل نہیں';

  @override
  String get progressNextTitle => 'اگلا قدم';

  @override
  String progressNextWeek1(int day) {
    return 'پہلا ہفتہ دن $day کے ساتھ جاری رکھیں۔';
  }

  @override
  String get progressNextPlan =>
      'پہلا ہفتہ مکمل ہو گیا۔ مشق کے منصوبے کی سرگرمیاں تیار ہیں۔';

  @override
  String progressNextRecheck(int sequence, int remaining) {
    return 'جائزہ $sequence کا وقت ہو گیا ہے۔ $remaining سرگرمیاں باقی ہیں۔';
  }

  @override
  String get progressOpenToday => 'آج کی سرگرمیاں کھولیں';

  @override
  String progressDaysSummary(int completed, int total) {
    return '$total میں سے $completed دن مکمل';
  }

  @override
  String get progressFinishedActivities =>
      'مکمل یا فی الحال چھوڑ دی گئی سرگرمیاں';

  @override
  String get progressSuggestedGames => 'تجویز کردہ کھیل';

  @override
  String get progressNoGames => 'ابھی کھیلنے کے لیے کوئی کھیل دستیاب نہیں۔';

  @override
  String get progressUpcomingActivities => 'شیڈول میں دیگر سرگرمیاں';

  @override
  String get progressCurrentActivities => 'موجودہ سرگرمیاں';

  @override
  String get progressOptionalPractice => 'اختیاری مشق';

  @override
  String get progressPracticeAreas => 'مشق کے شعبے';

  @override
  String get progressPlanTitle => 'مشق کا منصوبہ';

  @override
  String get progressPlanLocked =>
      'پہلے ہفتے کے تمام 7 دن مکمل ہونے کے بعد مشق کا منصوبہ کھلے گا۔';

  @override
  String get progressPlanEmpty =>
      'اس منصوبے میں ابھی کوئی مشق کا شعبہ شامل نہیں ہے۔';

  @override
  String get progressPlanUnavailable =>
      'مشق کے منصوبے کی تفصیلات ابھی دستیاب نہیں ہیں۔';

  @override
  String get progressScheduleUnavailable =>
      'آج کی سرگرمیاں ابھی دستیاب نہیں ہیں۔';

  @override
  String get progressRecheckTitle => '6 ہفتوں کا جائزہ';

  @override
  String progressRecheckCount(int done, int remaining) {
    return '$done مکمل، $remaining باقی';
  }

  @override
  String get progressLoading => 'پیش رفت اور منصوبہ لوڈ ہو رہا ہے…';

  @override
  String get todayLoading => 'آج کی سرگرمیاں لوڈ ہو رہی ہیں…';

  @override
  String todayNextWeek1(int day) {
    return 'دن $day مکمل کرنے کے لیے آج کی سرگرمیاں کھیلیں۔';
  }

  @override
  String get todayNextPlan =>
      'نیچے دی گئی کسی بھی مشق کی سرگرمی کا انتخاب کریں۔';

  @override
  String get todayNextRecheck =>
      'مشق کے منصوبے کو تازہ کرنے کے لیے نیچے دی گئی جائزے کی سرگرمیاں مکمل کریں۔';

  @override
  String get moduleFocusAttention => 'توجہ اور یکسوئی';

  @override
  String get moduleSpeechLanguage => 'بول چال اور زبان';

  @override
  String get moduleSocialEmotional => 'سماجی اور جذباتی مہارتیں';

  @override
  String get moduleConfidenceBuilder => 'خود اعتمادی';

  @override
  String get moduleRoutineSensory => 'معمول اور آرام';

  @override
  String get onbSchoolNotFound =>
      'یہ اسکول اب فہرست میں نہیں ہے۔ کوئی اور چنیں یا اسکول کا نام لکھیں۔';

  @override
  String get todayTitle => 'آج';

  @override
  String todayDayOfTotal(int day, int total) {
    return '$total میں سے دن $day';
  }

  @override
  String get todayRecheck => 'جائزے کی سرگرمیاں';

  @override
  String get todayNoActivities => 'ابھی کھیلنے کے لیے کوئی سرگرمی نہیں ہے۔';

  @override
  String get todayReoffers => 'چاہیں تو دوبارہ کھیلیں';

  @override
  String get todayPlaceholder => 'یہ سرگرمی جلد دستیاب ہوگی۔';

  @override
  String get todayPlay => 'کھیلیں';

  @override
  String get todayContinue => 'جاری رکھیں';

  @override
  String get todayContinueActivity => 'سرگرمی جاری رکھیں';

  @override
  String get todaySkip => 'ابھی چھوڑ دیں';

  @override
  String get todayFinish => 'نشست ختم کریں';

  @override
  String get todaySaved => 'اس آلے پر محفوظ ہے۔ ہم وقت ہونے کا انتظار ہے۔';

  @override
  String get todayMoodBefore => 'کھیلنے سے پہلے کیسا محسوس ہو رہا ہے؟';

  @override
  String get todayMoodAfter => 'کھیلنے کے بعد کیسا محسوس ہو رہا ہے؟';

  @override
  String get todayMoodSkip => 'سوال چھوڑ دیں';

  @override
  String get moodVeryLow => 'بہت اداس';

  @override
  String get moodLow => 'اداس';

  @override
  String get moodOkay => 'ٹھیک';

  @override
  String get moodGood => 'اچھا';

  @override
  String get moodVeryGood => 'بہت اچھا';

  @override
  String get starsTitle => 'تارے، بادل نہیں';

  @override
  String get starsInstructions => 'تارے کو چھوئیں۔ بادل دکھے تو انتظار کریں۔';

  @override
  String get starsReady => 'کھیل شروع کریں';

  @override
  String get starsStop => 'ابھی رک جائیں';

  @override
  String get starsEffort => 'کوشش کرنے کا شکریہ!';

  @override
  String get starsStar => 'تارا';

  @override
  String get starsCloud => 'بادل';

  @override
  String get starsWait => 'تیار ہو جائیں';

  @override
  String get starsStorageError => 'جواب محفوظ نہیں ہو سکا۔ دوبارہ کوشش کریں۔';

  @override
  String get todayDone => 'ابھی کے لیے مکمل';

  @override
  String get todayBack => 'سرگرمیوں پر واپس جائیں';

  @override
  String get activitySensory => 'آرام کی ترتیبات';

  @override
  String get activityWhichWord => 'کون سا لفظ؟';

  @override
  String get activityPond => 'تالاب دیکھیں';

  @override
  String get activityFollow => 'ہدایات پر عمل کریں';

  @override
  String get activityCopy => 'نقش دہرائیں';

  @override
  String get activityStory => 'کہانی اور سوالات';

  @override
  String get activityRead => 'پڑھیں اور جواب دیں';

  @override
  String get activitySpeak => 'یہ جملہ بولیں';

  @override
  String get activityPicture => 'تصویر کا نام بتائیں';

  @override
  String get activityRetell => 'کہانی دوبارہ سنائیں';

  @override
  String get activityFeel => 'انہیں کیسا لگ رہا ہے؟';

  @override
  String get activityWhat => 'آپ کیا کریں گے؟';

  @override
  String get activityOops => 'پھر کوشش کریں';

  @override
  String get activityLevel => 'درجہ چنیں';

  @override
  String get activityAbout => 'میرے بارے میں';

  @override
  String get appTitle => 'سفر';

  @override
  String get languageLabel => 'زبان';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUrdu => 'اردو';

  @override
  String get languageRomanUrdu => 'Roman Urdu';

  @override
  String get loginTitle => 'سائن اِن';

  @override
  String get loginPhonePrompt => 'آپ کا فون نمبر';

  @override
  String get loginPhoneInvalid =>
      'براہِ کرم پاکستانی موبائل نمبر لکھیں، جیسے 0300 1234567۔';

  @override
  String get loginSendCode => 'مجھے کوڈ بھیجیں';

  @override
  String loginCodePrompt(String phone) {
    return 'وہ 6 ہندسوں کا کوڈ لکھیں جو ہم نے $phone پر بھیجا ہے';
  }

  @override
  String get loginCodeInvalid => 'کوڈ 6 ہندسوں کا ہوتا ہے۔';

  @override
  String get loginVerify => 'سائن اِن کریں';

  @override
  String get loginChangeNumber => 'دوسرا نمبر استعمال کریں';

  @override
  String get loginWrongCode =>
      'یہ کوڈ نہیں چلا۔ براہِ کرم دیکھ کر دوبارہ لکھیں۔';

  @override
  String get loginTooManyRequests =>
      'بہت زیادہ کوڈ مانگے گئے ہیں۔ براہِ کرم چند منٹ انتظار کر کے دوبارہ کوشش کریں۔';

  @override
  String loginDevCode(String code) {
    return 'ڈیولپمنٹ کوڈ: $code';
  }

  @override
  String get errorNoConnection =>
      'ابھی سفر سے رابطہ نہیں ہو پا رہا۔ براہِ کرم انٹرنیٹ دیکھ کر دوبارہ کوشش کریں۔';

  @override
  String get errorGeneric => 'کچھ گڑبڑ ہو گئی۔ براہِ کرم دوبارہ کوشش کریں۔';

  @override
  String get homeSignedIn => 'آپ سائن اِن ہو گئے ہیں۔';

  @override
  String get signOut => 'سائن آؤٹ';

  @override
  String get debugQueueTitle => 'ایونٹ قطار (ڈیبگ)';

  @override
  String debugQueuePending(int count) {
    return 'بھیجنے کے منتظر: $count';
  }

  @override
  String debugQueueParked(int count) {
    return 'روکے گئے (سرور نے نہیں لیے): $count';
  }

  @override
  String debugLastSync(String result) {
    return 'آخری سنک: $result';
  }

  @override
  String get debugNever => 'ابھی نہیں';

  @override
  String get debugSyncNow => 'ابھی سنک کریں';

  @override
  String get debugChildId => 'بچے کی آئی ڈی';

  @override
  String get debugAddTestEvents => '3 ٹیسٹ ایونٹ شامل کریں';

  @override
  String get debugOpenQueue => 'ایونٹ قطار';

  @override
  String onbProgress(int current, int total) {
    return 'سوال $current از $total';
  }

  @override
  String get onbBack => 'واپس';

  @override
  String get onbNext => 'آگے';

  @override
  String get onbSkip => 'چھوڑ دیں';

  @override
  String get onbSubmit => 'محفوظ کریں اور مکمل کریں';

  @override
  String get onbAddChildTitle => 'بچہ شامل کریں';

  @override
  String get onbOptionsFailed =>
      'ابھی انتخاب لوڈ نہیں ہو رہے۔ براہِ کرم انٹرنیٹ دیکھیں۔';

  @override
  String get tryAgain => 'دوبارہ کوشش کریں';

  @override
  String get onbChoiceRequired => 'براہِ کرم ایک چنیں۔';

  @override
  String get onbConsentTitle => 'شروع کرنے سے پہلے';

  @override
  String get onbConsentIntro =>
      'سفر آپ کے جوابات سے آپ کے بچے کے لیے سرگرمیاں چنتا ہے۔ آپ محفوظ کرنے سے پہلے اپنے انتخاب دیکھ سکتے ہیں۔';

  @override
  String get onbConsentTerms =>
      'میں سفر کی شرائطِ استعمال اور رازداری کے نوٹس سے متفق ہوں';

  @override
  String get onbConsentTermsHelp =>
      'ضروری ہے۔ آپ کے بچے کی معلومات محفوظ رکھی جاتی ہیں اور آپ کی اجازت کے بغیر کسی کو نہیں دی جاتیں۔';

  @override
  String get onbConsentAudio => 'آواز کی ریکارڈنگ';

  @override
  String get onbConsentAudioHelp =>
      'کچھ سرگرمیوں میں بچے کو بولنا ہوتا ہے۔ کیا سفر یہ ریکارڈنگ رکھ سکتا ہے؟ اگر آپ منع کریں تو بچہ باقی سب کچھ پھر بھی کھیل سکتا ہے۔';

  @override
  String get onbConsentVideo => 'ویڈیو';

  @override
  String get onbConsentVideoHelp =>
      'کیا سفر کیمرے والی سرگرمیوں کی مختصر ویڈیوز رکھ سکتا ہے؟ آپ منع کر سکتے ہیں۔';

  @override
  String get onbConsentTeacher => 'استاد کے ساتھ شیئر کریں';

  @override
  String get onbConsentTeacherHelp =>
      'جس استاد کو آپ دعوت دیں، وہ دیکھ سکے کہ آپ کا بچہ کیسا کر رہا ہے۔ استاد آپ بعد میں چنیں گے۔';

  @override
  String get onbConsentTermsRequired =>
      'آگے بڑھنے کے لیے براہِ کرم شرائط سے اتفاق کریں۔';

  @override
  String get onbGuardianTitle => 'آپ کے بارے میں';

  @override
  String get onbGuardianName => 'آپ کا نام';

  @override
  String get onbGuardianRelationship => 'آپ بچے کے کیا لگتے ہیں؟';

  @override
  String get onbGuardianNameRequired => 'براہِ کرم اپنا نام لکھیں۔';

  @override
  String get relMother => 'والدہ';

  @override
  String get relFather => 'والد';

  @override
  String get relGuardian => 'سرپرست';

  @override
  String get relTeacher => 'استاد';

  @override
  String get onbChildNameTitle => 'آپ کے بچے کا نام یا پیار کا نام کیا ہے؟';

  @override
  String get onbChildNameRequired => 'براہِ کرم نام یا پیار کا نام لکھیں۔';

  @override
  String get onbDobTitle => 'آپ کا بچہ کب پیدا ہوا؟';

  @override
  String get onbDobHelp => 'سفر 5 سے 12 سال کے بچوں کے لیے بنایا گیا ہے۔';

  @override
  String get onbDobPick => 'تاریخ چنیں';

  @override
  String get onbDobChange => 'تاریخ بدلیں';

  @override
  String get onbDobRequired => 'براہِ کرم تاریخِ پیدائش چنیں۔';

  @override
  String get onbDobOutOfRange =>
      'سفر 5 سے 12 سال کے بچوں کے لیے ہے، اس لیے یہ تاریخ استعمال نہیں ہو سکتی۔ براہِ کرم دیکھ لیں۔';

  @override
  String get onbAreaTitle => 'آپ کہاں رہتے ہیں؟';

  @override
  String get areaKarachi => 'کراچی';

  @override
  String get areaLahore => 'لاہور';

  @override
  String get areaIslamabad => 'اسلام آباد';

  @override
  String get areaRawalpindi => 'راولپنڈی';

  @override
  String get areaFaisalabad => 'فیصل آباد';

  @override
  String get areaMultan => 'ملتان';

  @override
  String get areaPeshawar => 'پشاور';

  @override
  String get areaQuetta => 'کوئٹہ';

  @override
  String get areaOther => 'کہیں اور';

  @override
  String get onbSchoolingTitle => 'کیا آپ کا بچہ اسکول جاتا ہے؟';

  @override
  String get schoolingSchool => 'جی ہاں، اسکول جاتا ہے';

  @override
  String get schoolingHome => 'نہیں، گھر پر پڑھتا ہے';

  @override
  String get onbSchoolTitle => 'کون سا اسکول؟';

  @override
  String get onbSchoolSearch => 'اسکول کا نام لکھ کر تلاش کریں';

  @override
  String get onbSchoolNoResults => 'اس نام کا کوئی اسکول نہیں ملا۔';

  @override
  String get onbSchoolNotListed => 'میرے بچے کا اسکول فہرست میں نہیں ہے';

  @override
  String get onbSchoolBackToSearch => 'فہرست میں تلاش کریں';

  @override
  String get onbSchoolNewName => 'اسکول کا نام';

  @override
  String get onbSchoolRequired => 'براہِ کرم اسکول چنیں یا اس کا نام لکھیں۔';

  @override
  String get onbGradeTitle => 'آپ کا بچہ کس جماعت میں ہے؟';

  @override
  String get gradePlaygroup => 'پلے گروپ';

  @override
  String get gradeNursery => 'نرسری';

  @override
  String get gradePrep => 'پریپ';

  @override
  String gradeClass(String number) {
    return 'جماعت $number';
  }

  @override
  String get onbLanguagesTitle => 'گھر میں کون سی زبانیں بولی جاتی ہیں؟';

  @override
  String get onbLanguagesHelp => 'جتنی بھی ہوں، سب چنیں۔';

  @override
  String get onbLanguagesRequired => 'براہِ کرم کم از کم ایک چنیں۔';

  @override
  String get langUrdu => 'اردو';

  @override
  String get langEnglish => 'انگریزی';

  @override
  String get langPunjabi => 'پنجابی';

  @override
  String get langPashto => 'پشتو';

  @override
  String get langSindhi => 'سندھی';

  @override
  String get langOther => 'کوئی اور زبان';

  @override
  String get onbGenderTitle => 'آپ کا بچہ';

  @override
  String get onbOptionalHelp => 'آپ یہ سوال چھوڑ سکتے ہیں۔';

  @override
  String get genderMale => 'لڑکا';

  @override
  String get genderFemale => 'لڑکی';

  @override
  String get genderOther => 'دیگر';

  @override
  String get genderPreferNot => 'نہیں بتانا چاہتے';

  @override
  String get onbAvatarTitle => 'اپنے بچے کے لیے ایک تصویر چنیں';

  @override
  String get onbAvatarHelp => 'بچہ اسے بعد میں خود چن یا بدل سکتا ہے۔';

  @override
  String get avatarFox => 'لومڑی';

  @override
  String get avatarOwl => 'الو';

  @override
  String get avatarPanda => 'پانڈا';

  @override
  String get avatarRobot => 'روبوٹ';

  @override
  String get avatarStar => 'ستارہ';

  @override
  String get onbReviewTitle => 'اپنے جوابات دیکھ لیں';

  @override
  String get onbReviewEdit => 'بدلیں';

  @override
  String get onbReviewPhone => 'آپ کا فون';

  @override
  String get onbReviewConsent => 'اجازتیں';

  @override
  String get onbReviewGuardian => 'آپ';

  @override
  String get onbReviewChild => 'بچہ';

  @override
  String get onbReviewDob => 'تاریخِ پیدائش';

  @override
  String get onbReviewArea => 'علاقہ';

  @override
  String get onbReviewSchooling => 'اسکول';

  @override
  String get onbReviewGrade => 'جماعت';

  @override
  String get onbReviewLanguages => 'گھر کی زبانیں';

  @override
  String get onbReviewGender => 'جنس';

  @override
  String get onbReviewAvatar => 'تصویر';

  @override
  String get onbNotGiven => 'نہیں بتایا';

  @override
  String get onbYes => 'ہاں';

  @override
  String get onbNo => 'نہیں';

  @override
  String onbConsentSummary(
    String terms,
    String audio,
    String video,
    String teacher,
  ) {
    return 'شرائط: $terms۔ آواز: $audio۔ ویڈیو: $video۔ استاد: $teacher۔';
  }

  @override
  String get onbSubmitNeedsLook => 'کچھ جوابات دوبارہ دیکھنے ہیں۔';

  @override
  String get pickerTitle => 'کون کھیل رہا ہے؟';

  @override
  String get pickerAddChild => 'بچہ شامل کریں';

  @override
  String get pickerResumeChild => 'بچہ شامل کرنا جاری رکھیں';

  @override
  String get onbDraftRestored => 'آپ کا محفوظ سیٹ اپ ڈرافٹ بحال ہو گیا ہے۔';

  @override
  String get onbDiscardDraft => 'نئے سرے سے شروع کریں';

  @override
  String get onbReloadOptions => 'اختیارات دوبارہ لوڈ کریں';

  @override
  String get editProfileTitle => 'پروفائل میں ترمیم';

  @override
  String get editProfileButton => 'ترمیم کریں';

  @override
  String get editProfileSave => 'تبدیلیاں محفوظ کریں';

  @override
  String get editProfileSaved => 'پروفائل اپ ڈیٹ ہو گیا۔';

  @override
  String get editConsentSection => 'اجازتیں اپ ڈیٹ کریں';

  @override
  String get editConsentHelp =>
      'صرف اس صورت میں منتخب کریں جب آپ نئی اجازتیں محفوظ کرنا چاہیں۔';

  @override
  String get accessChangedError =>
      'اس بچے تک آپ کی رسائی تبدیل ہو گئی ہے۔ تازہ کرنے کے لیے بچوں کی فہرست پر واپس جائیں۔';

  @override
  String get accessRoleError =>
      'یہ اکاؤنٹ بچوں کی فہرست نہیں کھول سکتا۔ سائن آؤٹ کریں یا اپنا کردار چیک کریں۔';

  @override
  String get returnToChildren => 'بچوں کی فہرست پر واپس جائیں';

  @override
  String ageBand(String from, String to) {
    return 'عمر $from سے $to';
  }

  @override
  String homePlaying(String name) {
    return '$name کھیل رہا ہے';
  }

  @override
  String get homeChangeChild => 'بچہ بدلیں';

  @override
  String get dashboardRoleUnavailable =>
      'ہم آپ کے اکاؤنٹ کی تصدیق نہیں کر سکے۔ انٹرنیٹ سے جڑ کر دوبارہ کوشش کریں۔';

  @override
  String get dashboardTeacher => 'استاد';

  @override
  String get dashboardTherapist => 'معالج';

  @override
  String get dashboardAdmin => 'منتظم';

  @override
  String get dashboardAdminLanding =>
      'آپ Safar میں منتظم کے طور پر سائن ان ہیں۔';

  @override
  String get dashboardAccessChanged =>
      'رسائی بدل گئی ہے۔ دستیاب معلومات دیکھنے کے لیے تازہ کریں۔';

  @override
  String get dashboardNoChildren => 'ابھی کسی بچے تک آپ کو رسائی نہیں دی گئی۔';

  @override
  String get dashboardRefresh => 'تازہ کریں';

  @override
  String get dashboardLastOpened => 'آخری بار کھولا گیا';

  @override
  String get dashboardAssignments => 'دی گئی مشق';

  @override
  String get dashboardReview => 'مشق کا جائزہ';

  @override
  String get dashboardAssign => 'کھیل تجویز کریں';

  @override
  String get dashboardNoAssignments => 'ابھی کوئی کھیل تجویز نہیں کیا گیا۔';

  @override
  String get dashboardAssigned => 'کھیلنے کے لیے تیار';

  @override
  String get dashboardGame => 'کھیل';

  @override
  String get dashboardDueDate => 'آخری تاریخ';

  @override
  String get dashboardDueOptional => 'آخری تاریخ شامل کریں (اختیاری)';

  @override
  String get dashboardClearDate => 'تاریخ ہٹائیں';

  @override
  String get dashboardCancel => 'منسوخ کریں';

  @override
  String get dashboardBaseline => 'ابتدائی کارکردگی';

  @override
  String get dashboardLatestRecheck => 'تازہ ترین جائزہ';

  @override
  String get dashboardNoScores => 'اس جائزے کے نتائج دستیاب نہیں ہیں۔';

  @override
  String get dashboardNoRecheck => 'ابھی دوبارہ جائزہ نہیں ہوا۔';

  @override
  String get dashboardOverride => 'مشق کا منصوبہ بدلیں';

  @override
  String get dashboardPlanHistory => 'منصوبوں کا ریکارڈ';

  @override
  String dashboardPlanVersion(int version) {
    return 'ورژن $version';
  }

  @override
  String get dashboardWeightsHint =>
      'شامل کیے جانے والے ہر شعبے کا حصہ درج کریں۔ کل فیصد 100 ہونا چاہیے۔';

  @override
  String get dashboardReason => 'تبدیلی کی وجہ';

  @override
  String get dashboardReasonRequired => 'محفوظ کرنے سے پہلے وجہ لکھیں۔';

  @override
  String get dashboardSave => 'محفوظ کریں';

  @override
  String get dashboardSharing => 'رسائی کی شراکت';

  @override
  String get dashboardGrant => 'رسائی دیں';

  @override
  String get dashboardNoShares => 'ابھی عملے کو رسائی نہیں دی گئی۔';

  @override
  String get dashboardRevoke => 'رسائی ختم کریں';

  @override
  String get dashboardRevokeConfirm => 'اس بچے تک اس فرد کی رسائی ختم کریں؟';

  @override
  String get dashboardRestoreConfirm => 'اس بچے تک اس فرد کو دوبارہ رسائی دیں؟';

  @override
  String get dashboardRevoked => 'رسائی ختم';

  @override
  String get dashboardAccessOn => 'رسائی فعال';

  @override
  String get dashboardAccessPaused => 'رسائی دستیاب نہیں';

  @override
  String get dashboardStaffPhone => 'عملے کے فرد کا رجسٹرڈ نمبر';

  @override
  String get dashboardStaffNotFound =>
      'اس نمبر اور کردار سے کوئی فعال اکاؤنٹ نہیں ملا۔';

  @override
  String get dashboardTeacherConsentOff =>
      'پہلے بچے کی رضامندی کی ترتیبات میں استاد کے لیے شراکت فعال کریں۔';

  @override
  String get dashboardSharingConsent => 'رضامندی کی ترتیبات بدلیں';

  @override
  String get dashboardPlayNext => 'اگلا کھیل';

  @override
  String get dashboardRecent => 'حالیہ سرگرمیاں';

  @override
  String get dashboardNoRecent => 'ابھی کوئی مکمل سرگرمی موجود نہیں۔';

  @override
  String get skillAttention => 'توجہ برقرار رکھنا';

  @override
  String get skillPause => 'رکنا اور انتظار کرنا';

  @override
  String get skillRemember => 'مراحل یاد رکھنا';

  @override
  String get skillListen => 'سن کر سمجھنا';

  @override
  String get skillRead => 'پڑھ کر سمجھنا';

  @override
  String get skillSounds => 'آوازوں کا فرق سننا';

  @override
  String get skillFeelings => 'جذبات پہچاننا';

  @override
  String get skillChoices => 'دوسروں کے ساتھ فیصلے کرنا';

  @override
  String get skillKeepTrying => 'کوشش جاری رکھنا';

  @override
  String get skillSpeak => 'آوازیں ادا کرنا';

  @override
  String get skillExpress => 'خیالات کا اظہار';

  @override
  String get skillConversation => 'بات چیت میں باری لینا';

  @override
  String get copyPatternInstructions =>
      'بلاکس کو ایک ایک کر کے روشن ہوتے دیکھیں۔ پھر انہی بلاکس کو اسی ترتیب سے دبائیں۔';

  @override
  String get copyPatternWatch => 'ترتیب دیکھیں...';

  @override
  String get copyPatternTap => 'اب آپ کی باری! بلاکس کو اسی ترتیب سے دبائیں۔';

  @override
  String copyPatternRound(int current, int total) {
    return 'ترتیب $current از $total';
  }

  @override
  String copyPatternProgress(int tapped, int total) {
    return '$total میں سے $tapped دبائے';
  }

  @override
  String copyPatternBlockLabel(int number) {
    return 'بلاک $number';
  }

  @override
  String get teacherClassesTitle => 'کلاسیں';

  @override
  String get teacherSharedLearnersTitle => 'شریک کردہ بچے';

  @override
  String get teacherCreateClass => 'کلاس بنائیں';

  @override
  String get teacherClassNameHint => 'کلاس کا نام (مثلاً: جماعت 2 صبح)';

  @override
  String get teacherClassNameRequired => 'براہ کرم کلاس کا نام لکھیں۔';

  @override
  String get teacherNoClasses =>
      'ابھی کوئی کلاس نہیں ہے۔ بچوں کو منظم کرنے اور ایک ساتھ کھیل تجویز کرنے کے لیے کلاس بنائیں۔';

  @override
  String teacherClassEligibleCount(int count) {
    return 'فعال بچے: $count';
  }

  @override
  String teacherClassUnavailableCount(int count) {
    return 'غیر دستیاب: $count';
  }

  @override
  String get teacherAddLearner => 'بچہ شامل کریں';

  @override
  String get teacherNoMoreLearners =>
      'تمام شریک کردہ بچے پہلے سے اس کلاس میں شامل ہیں۔';

  @override
  String get teacherAssignToClass => 'کلاس کو کھیل دیں';

  @override
  String get teacherSelectLearners => 'بچے منتخب کریں';

  @override
  String get teacherSelectOneLearner => 'کم از کم ایک بچہ منتخب کریں۔';

  @override
  String get teacherClassNoLearners =>
      'اس کلاس میں ابھی کوئی بچہ نہیں ہے۔ وہ بچے شامل کریں جن تک آپ کو رسائی دی گئی ہے۔';

  @override
  String get teacherLearnerUnavailableTitle => 'بچے تک رسائی دستیاب نہیں';

  @override
  String get teacherLearnerUnavailableBody =>
      'اس بچے کی شراکت روک دی گئی یا ختم کر دی گئی ہے۔ نجی تفصیلات نہیں دکھائی جاتیں۔';

  @override
  String get teacherRemoveFromClass => 'کلاس سے ہٹائیں';

  @override
  String get teacherRemoveLearnerConfirm => 'اس بچے کو کلاس سے ہٹائیں؟';

  @override
  String teacherAssignedSummary(int count) {
    return 'محفوظ شدہ تفویضات: $count';
  }

  @override
  String get teacherAssignedAlreadySent =>
      'یہ گروپ تفویض پہلے ہی محفوظ ہو چکی ہے۔';

  @override
  String get historyTitle => 'سیکھنے کا ریکارڈ';

  @override
  String get historyLoading => 'سیکھنے کا ریکارڈ لوڈ ہو رہا ہے...';

  @override
  String get historyFilterAll => 'تمام وقت';

  @override
  String get historyFilter7Days => 'پچھلے 7 دن';

  @override
  String get historyFilter30Days => 'پچھلے 30 دن';

  @override
  String get historyEmptyAll =>
      'ابھی کوئی سرگرمی محفوظ نہیں ہوئی۔ مکمل، چھوڑے گئے، اور تفویض کردہ کھیل یہاں نظر آئیں گے۔';

  @override
  String get historyEmptyRange =>
      'اس مدت میں کوئی سرگرمی موجود نہیں۔ وسیع تر وقت کا انتخاب کریں۔';

  @override
  String historyCompletedDaysList(String days) {
    return 'مکمل شدہ ہفتہ 1 کے دن: $days';
  }

  @override
  String get historyNextHeading => 'آگے کیا مشق کریں';

  @override
  String historyNextAssigned(String games) {
    return 'استاد کی جانب سے دیے گئے کھیل: $games';
  }

  @override
  String historyNextPlanFocus(String areas) {
    return 'موجودہ توجہ کے شعبے: $areas';
  }

  @override
  String get historyBaselineRecorded =>
      'ہفتہ 1 سے ابتدائی نقطہ محفوظ ہو چکا ہے۔ آئندہ جائزے صرف آپ کے بچے کے اپنے ابتدائی نقطے سے موازنہ کرتے ہیں۔';

  @override
  String historyBaselineRecheckNote(int steady, int total) {
    return 'بچے کے اپنے ابتدائی نقطے کے مقابلے میں $total میں سے $steady شعبے مستحکم یا بہتر ہو رہے ہیں۔';
  }

  @override
  String get historyCategoryWeek1 => 'ہفتہ 1';

  @override
  String historyCategoryWeek1Day(int day) {
    return 'ہفتہ 1 · دن $day';
  }

  @override
  String get historyCategoryAssigned => 'تفویض کردہ مشق';

  @override
  String get historyCategoryPractice => 'مشق';

  @override
  String historyCategoryRecheck(int number) {
    return 'جائزہ $number';
  }

  @override
  String get historyStatusCompleted => 'مکمل';

  @override
  String get historyStatusSkipped => 'چھوڑا گیا';

  @override
  String get historyStatusStopped => 'جلدی روکا گیا';

  @override
  String get historyStatusAssigned => 'تفویض کردہ';

  @override
  String get historyDescStars =>
      'توجہ برقرار رکھنے اور ٹیپ کرنے سے پہلے رکنے کی مشق کی۔';

  @override
  String get historyDescPond =>
      'پرسکون انداز میں دیکھنے اور ہدف پہچاننے کی مشق کی۔';

  @override
  String get historyDescWhichWord =>
      'ملتے جلتے الفاظ کو غور سے سننے کی مشق کی۔';

  @override
  String get historyDescCopyPattern =>
      'بلاکس کی ترتیب یاد رکھنے اور دہرانے کی مشق کی۔';

  @override
  String get historyDescSensory =>
      'آرام دہ آواز، رنگ اور رفتار کی ترتیبات منتخب کیں۔';

  @override
  String get historyDescDefault =>
      'Safar میں روزمرہ سیکھنے کی مہارتوں کی مشق کی۔';

  @override
  String get adminTabStaff => 'عملے کی فہرست';

  @override
  String get adminTabReviews => 'جائزہ قطار';

  @override
  String get adminAddStaff => 'عملے کا فرد شامل کریں';

  @override
  String get adminStaffNameHint => 'پورا نام (مثلاً: Demo Teacher Two)';

  @override
  String get adminStaffNameRequired => 'براہ کرم نام درج کریں۔';

  @override
  String get adminStaffPhoneHint => 'فون نمبر (مثلاً: +923001234567)';

  @override
  String get adminStaffPhoneRequired => 'براہ کرم درست فون نمبر درج کریں۔';

  @override
  String get adminStaffPhoneExists => 'اس فون نمبر پر پہلے سے اکاؤنٹ موجود ہے۔';

  @override
  String get adminFilterAll => 'سب';

  @override
  String get adminFilterActive => 'فعال';

  @override
  String get adminFilterDeactivated => 'غیر فعال';

  @override
  String get adminStatusActive => 'فعال';

  @override
  String get adminStatusDeactivated => 'غیر فعال';

  @override
  String get adminDeactivateConfirm =>
      'اس اکاؤنٹ کو غیر فعال کرنے سے تمام فعال سیشن فوری ختم ہو جائیں گے اور آئندہ سائن ان بند ہو جائے گا۔';

  @override
  String get adminDeactivateReasonHint => 'غیر فعال کرنے کی وجہ';

  @override
  String get adminDeactivateReasonRequired =>
      'غیر فعال کرنے سے پہلے وجہ لکھیں۔';

  @override
  String get adminAuditTitle => 'اکاؤنٹ آڈٹ ریکارڈ';

  @override
  String get adminAuditButton => 'آڈٹ ریکارڈ';

  @override
  String get adminAuditCreated => 'اکاؤنٹ بنایا گیا';

  @override
  String get adminAuditDeactivated => 'اکاؤنٹ غیر فعال کیا گیا';

  @override
  String get adminAuditEmpty => 'ابھی کوئی آڈٹ ریکارڈ موجود نہیں۔';

  @override
  String get adminLoadMore => 'مزید لوڈ کریں';

  @override
  String get adminQueueSafety => 'حفاظتی اشارے';

  @override
  String get adminQueueSupport => 'معاونت کی اطلاعات';

  @override
  String get adminStatusOpen => 'کھلا';

  @override
  String get adminStatusReviewed => 'جائزہ لیا گیا';

  @override
  String get adminStatusReferred => 'حوالہ دیا گیا';

  @override
  String get adminStatusDismissed => 'خارج کیا گیا';

  @override
  String get adminStatusPending => 'جائزے کے منتظر';

  @override
  String get adminStatusConfirmed => 'تصدیق شدہ';

  @override
  String get adminNoReviewItems => 'اس وقت اس قطار میں کوئی آئٹم نہیں ہے۔';

  @override
  String get adminReviewActionTitle => 'جائزہ کارروائی کی تصدیق';

  @override
  String get adminReviewNoteHint => 'اختیاری جائزہ نوٹ';

  @override
  String get adminReviewMarkReviewed => 'جائزہ مکمل';

  @override
  String get adminReviewMarkReferred => 'حوالہ دیں';

  @override
  String get adminReviewMarkDismissed => 'خارج کریں';

  @override
  String get adminReviewConfirmSignal => 'تصدیق کریں';

  @override
  String get adminReviewSignalPrompt =>
      'کیا اس معاونت کی اطلاع کی حیثیت تبدیل کریں؟ یہ کارروائی آپ کے منتظم اکاؤنٹ کے ساتھ محفوظ ہوگی۔';

  @override
  String adminChildRef(String id) {
    return 'بچے کا آئی ڈی: $id';
  }

  @override
  String get adminTabAudit => 'رسائی کی تاریخ';

  @override
  String get adminTabContent => 'مواد کا جائزہ';

  @override
  String get auditStaffId => 'عملے کی شناخت';

  @override
  String get auditApply => 'فلٹر لگائیں';

  @override
  String get auditActionGrant => 'رسائی دی گئی';

  @override
  String get auditActionRevoke => 'رسائی ختم کی گئی';

  @override
  String get auditActionStaffCreated => 'عملہ شامل کیا گیا';

  @override
  String get auditActionStaffDeactivated => 'عملہ غیر فعال کیا گیا';

  @override
  String get auditActionChildAccess => 'بچے تک رسائی';

  @override
  String get auditOutcomeGranted => 'منظور';

  @override
  String get auditOutcomeDenied => 'مسترد';

  @override
  String get auditOutcomeRecorded => 'محفوظ';

  @override
  String get auditFilterFromDate => 'شروع کی تاریخ';

  @override
  String get auditFilterToDate => 'آخری تاریخ';

  @override
  String get auditClearFilters => 'فلٹر صاف کریں';

  @override
  String get auditNoEvents => 'ان فلٹرز کے مطابق کوئی آڈٹ ریکارڈ نہیں۔';

  @override
  String get auditDetailTitle => 'آڈٹ ریکارڈ کی تفصیل';

  @override
  String auditActorLabel(String name) {
    return 'کارروائی کنندہ: $name';
  }

  @override
  String auditTargetLabel(String name) {
    return 'متعلقہ فرد: $name';
  }

  @override
  String get contentNewDraft => 'نیا مسودہ ورژن';

  @override
  String get contentVersionHint => 'ورژن (مثلاً: 2026.12.2)';

  @override
  String get contentVersionRequired => '2026.12.2 جیسا ورژن لکھیں۔';

  @override
  String get contentVersionExists =>
      'اس سرگرمی کے لیے یہ ورژن پہلے سے موجود ہے۔';

  @override
  String get contentStatusDraft => 'مسودہ';

  @override
  String get contentStatusApproved => 'منظور شدہ';

  @override
  String get contentStatusPublished => 'شائع شدہ';

  @override
  String get contentSourceBuiltin => 'بنیادی';

  @override
  String get contentLocalesReady => 'منظور شدہ زبانیں تیار';

  @override
  String get contentLocalesMissing => 'منظور شدہ زبانیں نامکمل';

  @override
  String get contentAssetsReady => 'وسائل تیار';

  @override
  String get contentAssetsMissing => 'وسائل نامکمل';

  @override
  String get contentApproveButton => 'منظور کریں';

  @override
  String get contentApproveTitle => 'مواد کا مسودہ منظور کریں';

  @override
  String get contentApproveNoteHint => 'منظوری کا جائزہ نوٹ';

  @override
  String get contentApproveNoteRequired =>
      'محفوظ کرنے سے پہلے منظوری کا نوٹ لکھیں۔';

  @override
  String get contentPublishButton => 'شائع کریں';

  @override
  String get contentPublishTitle => 'مواد کا ورژن شائع کریں';

  @override
  String get contentPublishConfirm =>
      'کیا یہ منظور شدہ ورژن شائع کریں؟ نئی مشقیں اس ورژن پر چلیں گی جبکہ جاری مشقیں اپنے اصل ورژن پر رہیں گی۔';

  @override
  String get contentNoVersions => 'اس فلٹر کے مطابق کوئی ورژن موجود نہیں۔';

  @override
  String get calendarCancelled =>
      'یہ کام منسوخ ہو چکا ہے اور تبدیل نہیں ہو سکتا۔';

  @override
  String get calendarCompleted => 'مکمل شدہ کام تبدیل نہیں ہو سکتا۔';

  @override
  String get calendarRevoked =>
      'اس بچے کے لیے استاد کی رسائی واپس لے لی گئی ہے۔';

  @override
  String get teacherCalendarTitle => 'کیلنڈر اور فالو اپ';

  @override
  String get teacherCoverageTitle => 'مشق کی تکمیل';

  @override
  String get teacherBucketUpcoming => 'آنے والی';

  @override
  String get teacherBucketPastDue => 'مقررہ تاریخ گزر گئی';

  @override
  String get teacherBucketCompleted => 'مکمل';

  @override
  String get teacherBucketCancelled => 'منسوخ';

  @override
  String get teacherNoAssignmentsInBucket =>
      'اس فہرست میں ابھی کوئی مشق موجود نہیں۔';

  @override
  String get teacherRescheduleButton => 'تاریخ بدلیں';

  @override
  String get teacherRescheduleTitle => 'آخری تاریخ تبدیل کریں';

  @override
  String get teacherRescheduleNoteHint => 'اس تبدیلی کے لیے اختیاری نوٹ';

  @override
  String get teacherCancelAssignmentButton => 'منسوخ کریں';

  @override
  String get teacherCancelAssignmentTitle => 'مشق منسوخ کریں';

  @override
  String get teacherCancelAssignmentConfirm =>
      'کیا یہ زیر التواء مشق منسوخ کریں؟ یہ بچے کی فعال فہرست سے ہٹ جائے گی جبکہ تاریخ اور ہفتہ 1 محفوظ رہیں گے۔';

  @override
  String get teacherClearDueDate => 'آخری تاریخ ہٹائیں';

  @override
  String teacherAssignmentHistoryCount(int count) {
    return '$count تبدیلی محفوظ';
  }

  @override
  String teacherCoverageProgress(int completed, int assigned) {
    return '$assigned میں سے $completed مکمل';
  }

  @override
  String teacherCoveragePendingCount(int count) {
    return '$count باقی';
  }

  @override
  String teacherCoveragePastDueCount(int count) {
    return '$count تاخیر کا شکار';
  }

  @override
  String get teacherCoverageAllClasses => 'تمام کلاسیں';

  @override
  String get teacherCoverageAllGames => 'تمام کھیل';

  @override
  String get teacherCoverageByGame => 'کھیل کے لحاظ سے';

  @override
  String get teacherCoverageFollowUps => 'فالو اپ درکار ہے';

  @override
  String get teacherCoverageNoData =>
      'ان فلٹرز کے مطابق کوئی اہل مشق موجود نہیں۔';

  @override
  String get teacherCoverageAllCaughtUp =>
      'ان فلٹرز کے لیے کوئی باقی فالو اپ نہیں۔';

  @override
  String get therapistTabReview => 'پیش رفت اور پلان';

  @override
  String get therapistTabGoals => 'اہداف اور فالو اپ';

  @override
  String get therapistTabNotes => 'مشق کے نوٹس';

  @override
  String get therapistAddGoal => 'سیکھنے کا ہدف شامل کریں';

  @override
  String get therapistGoalTitleHint => 'سیکھنے کا ہدف لکھیں';

  @override
  String get therapistGoalTitleRequired =>
      'محفوظ کرنے سے پہلے سیکھنے کا ہدف لکھیں۔';

  @override
  String get therapistGoalSuggestedGame => 'تجویز کردہ کھیل (اختیاری)';

  @override
  String get therapistGoalNoGame => 'کوئی خاص کھیل نہیں';

  @override
  String get therapistGoalFollowUpOptional => 'فالو اپ کی تاریخ (اختیاری)';

  @override
  String get therapistGoalNoteHint => 'اختیاری نوٹ';

  @override
  String therapistGoalFollowUpLabel(String date) {
    return 'فالو اپ: $date';
  }

  @override
  String get therapistGoalDue => 'فالو اپ کا وقت آ گیا';

  @override
  String therapistGoalUpdatedBy(String name) {
    return 'آخری تبدیلی: $name';
  }

  @override
  String get therapistGoalMarkReviewed => 'جائزہ مکمل کریں';

  @override
  String get therapistGoalReopen => 'دوبارہ کھولیں';

  @override
  String get therapistGoalHistoryTitle => 'ہدف کی تاریخ';

  @override
  String get therapistGoalHistoryButton => 'تاریخ';

  @override
  String get therapistGoalNoItems => 'اس فہرست میں ابھی کوئی ہدف موجود نہیں۔';

  @override
  String get therapistGoalActionCreated => 'ہدف بنایا گیا';

  @override
  String get therapistGoalActionUpdated => 'ہدف اپ ڈیٹ ہوا';

  @override
  String get therapistGoalActionReviewed => 'جائزہ مکمل ہوا';

  @override
  String get therapistGoalActionReopened => 'ہدف دوبارہ کھولا گیا';

  @override
  String get therapistNewNote => 'نیا مشقی نوٹ';

  @override
  String get therapistEditDraft => 'مسودہ تبدیل کریں';

  @override
  String get therapistNoteStatusDraft => 'مسودہ (نجی)';

  @override
  String get therapistNoteStatusShared => 'سرپرست کے ساتھ شیئر شدہ';

  @override
  String get therapistNoteFilterDrafts => 'مسودے';

  @override
  String get therapistNoteFilterShared => 'شیئر شدہ';

  @override
  String get therapistNoteActivityOptional => 'متعلقہ سرگرمی (اختیاری)';

  @override
  String get therapistNoteWhatHelpedLabel => 'کس چیز سے مدد ملی';

  @override
  String get therapistNoteWhatHelpedHint =>
      'لکھیں کہ مشق کے دوران بچے کو کس بات سے مدد ملی';

  @override
  String get therapistNoteTryNextLabel => 'اگلی بار کیا آزمائیں';

  @override
  String get therapistNoteTryNextHint =>
      'گھر پر آزمانے کے لیے آسان اگلا قدم لکھیں';

  @override
  String get therapistNoteFieldsRequired => 'دونوں خانے پُر کریں۔';

  @override
  String get therapistNotePreviewShare => 'پیش نظارہ اور شیئر';

  @override
  String get therapistNotePreviewTitle => 'سرپرست کے لیے پیش نظارہ';

  @override
  String get therapistNotePreviewIntro =>
      'بچے کے سرپرست کو یہ نوٹ سیکھنے کی تاریخ میں بالکل اسی طرح نظر آئے گا۔ شیئر ہونے کے بعد اس میں تبدیلی نہیں ہو سکے گی۔';

  @override
  String get therapistNoteConfirmShare => 'سرپرست کے ساتھ شیئر کریں';

  @override
  String get therapistNoteNoItems => 'اس فہرست میں ابھی کوئی نوٹ موجود نہیں۔';

  @override
  String get guardianSharedNotesHeading => 'معاون ٹیم کی جانب سے نوٹس';

  @override
  String guardianSharedNoteBy(String name, String date) {
    return '$name کی جانب سے شیئر کیا گیا · $date';
  }

  @override
  String get audioConsentOffNotice =>
      'اس بچے کے لیے آواز کی ریکارڈنگ بند ہے۔ آپ یہ مرحلہ چھوڑ کر باقی تمام کھیل کھیل سکتے ہیں۔';

  @override
  String get audioMicDeniedNotice =>
      'اس وقت مائیکروفون کی اجازت بند ہے۔ آپ کسی بھی وقت یہ مرحلہ چھوڑ سکتے ہیں۔';

  @override
  String get audioMicUnavailableNotice =>
      'اس ڈیوائس پر مائیکروفون دستیاب نہیں۔ آپ یہ مرحلہ چھوڑ سکتے ہیں۔';

  @override
  String get audioRecordStart => 'ریکارڈنگ شروع کریں';

  @override
  String get audioRecordStop => 'ریکارڈنگ بند کریں';

  @override
  String get audioRecordingInProgress =>
      'سن رہے ہیں... مکمل ہونے پر بند کریں دبائیں۔';

  @override
  String get audioPlayBack => 'دوبارہ سنیں';

  @override
  String get audioStopPlayback => 'آواز بند کریں';

  @override
  String get audioRecordAgain => 'دوبارہ ریکارڈ کریں';

  @override
  String get audioSaveUpload => 'ریکارڈنگ محفوظ کریں';

  @override
  String get devAccounts => 'ڈیولپمنٹ اکاؤنٹس';

  @override
  String get devAccountGuardian => 'سرپرست';

  @override
  String get devAccountTeacher => 'استاد';

  @override
  String get devAccountTherapist => 'تھراپسٹ';

  @override
  String get devAccountAdmin => 'ایڈمن';

  @override
  String get audioConsentCheckFailed =>
      'آڈیو کی اجازت چیک نہیں ہو سکی۔ دوبارہ کوشش کریں یا یہ مرحلہ چھوڑ دیں۔';

  @override
  String get audioRecordingFailed =>
      'آواز ریکارڈ نہیں ہو سکی۔ دوبارہ کوشش کریں۔';

  @override
  String get audioPlaybackFailed =>
      'ریکارڈنگ چل نہیں سکی۔ آپ اسے محفوظ کر سکتے ہیں یا دوبارہ ریکارڈ کر سکتے ہیں۔';

  @override
  String get audioPreparingUpload => 'اپ لوڈ کی تیاری ہو رہی ہے…';

  @override
  String get audioUploading => 'ریکارڈنگ اپ لوڈ ہو رہی ہے…';

  @override
  String get audioAttaching => 'ریکارڈنگ منسلک ہو رہی ہے…';

  @override
  String get audioPrepareFailed =>
      'اپ لوڈ کی تیاری نہیں ہو سکی۔ دوبارہ کوشش کریں۔';

  @override
  String get audioUploadFailed =>
      'ریکارڈنگ اپ لوڈ نہیں ہو سکی۔ دوبارہ کوشش کریں۔';

  @override
  String get audioAttachFailed =>
      'ریکارڈنگ منسلک نہیں ہو سکی۔ دوبارہ کوشش کریں۔';

  @override
  String get audioCopyStorageKey => 'اسٹوریج کلید کاپی کریں';

  @override
  String get audioStorageKeyCopied => 'اسٹوریج کلید کاپی ہو گئی۔';

  @override
  String get audioStorageKeyCopyFailed =>
      'اسٹوریج کلید کاپی نہیں ہو سکی۔ آپ اسے منتخب کر کے کاپی کر سکتے ہیں۔';

  @override
  String get audioUploadSaved => 'ریکارڈنگ بحفاظت محفوظ ہو گئی۔';

  @override
  String get audioUploadRetry => 'دوبارہ اپ لوڈ کریں';

  @override
  String get audioSkipNeutral => 'یہ مرحلہ چھوڑیں';

  @override
  String audioClipReady(String seconds) {
    return 'کلپ تیار ہے ($seconds سیکنڈ · 16 kHz WAV)';
  }

  @override
  String get debugVoiceCheckTitle => 'جملہ بولنے کی مشق کریں';

  @override
  String get debugVoiceCheckSubtitle =>
      'مشق کا جملہ ریکارڈ کریں اور اس کا تحریری متن دیکھیں۔ پہلے ہفتے کی پیش رفت اپنی جگہ رہے گی۔';

  @override
  String get debugVoiceCheckPrompt =>
      'کوئی مختصر جملہ بولیں، دوبارہ سنیں، اور اپ لوڈ کی جانچ کے لیے محفوظ کریں۔';

  @override
  String get debugVoiceCheckSkipped =>
      'مرحلہ آرام سے چھوڑ دیا گیا — کوئی ریکارڈنگ اپ لوڈ نہیں ہوئی۔';

  @override
  String get speakTextInstruction => 'تیار ہوں تو یہ جملہ بلند آواز میں پڑھیں۔';

  @override
  String get speakTextPrompt => 'آج سورج چمک رہا ہے۔';

  @override
  String get speechTranscriptPending =>
      'ریکارڈنگ محفوظ ہے۔ تحریری متن تیار ہو رہا ہے۔';

  @override
  String get speechTranscriptUnavailable =>
      'تحریری متن دستیاب نہیں۔ معالج ریکارڈنگ سن کر جائزہ لے سکتے ہیں۔';

  @override
  String get speechCheckTranscript => 'تحریری متن دیکھیں';

  @override
  String get speechReviewsTitle => 'گفتار کا جائزہ';

  @override
  String get speechReviewsEmpty => 'جائزے کے لیے کوئی ریکارڈنگ دستیاب نہیں۔';

  @override
  String get speechPracticeClip => 'مشق کی ریکارڈنگ';

  @override
  String get speechRate => 'ریکارڈنگ کا جائزہ دیں';

  @override
  String get speechRatingWhole => 'پورا جملہ سنائی دیا';

  @override
  String get speechRatingPart => 'جملے کا کچھ حصہ سنائی دیا';

  @override
  String get speechRatingUnable => 'جائزہ ممکن نہیں';
}

/// The translations for Urdu, using the Latin script (`ur_Latn`).
class AppLocalizationsUrLatn extends AppLocalizationsUr {
  AppLocalizationsUrLatn() : super('ur_Latn');

  @override
  String adminWelcome(String name) {
    return 'Khush aamdeed, $name';
  }

  @override
  String get adminDirectory => 'Amlay ki fehrist';

  @override
  String get adminCreate => 'Amlay ka account banayen';

  @override
  String get adminReviews => 'Jaizon ka safha';

  @override
  String get adminOverview => 'Amlay ka khulasa';

  @override
  String get adminTotal => 'Kul amla';

  @override
  String get adminActiveStaff => 'Faal amla';

  @override
  String get adminTeachers => 'Asatiza';

  @override
  String get adminTherapists => 'Therapists';

  @override
  String get adminInactiveStaff => 'Ghair faal amla';

  @override
  String get adminSearch => 'Naam ya mobile number se talash karen';

  @override
  String get adminRole => 'Kirdar';

  @override
  String get adminStatus => 'Account ki halat';

  @override
  String get adminAllRoles => 'Tamam kirdar';

  @override
  String get adminAllStatuses => 'Tamam halaten';

  @override
  String get adminActive => 'Faal';

  @override
  String get adminInactive => 'Ghair faal';

  @override
  String get adminNoStaff =>
      'Aap ki talash ya filter ke mutabiq koi rukan nahin mila.';

  @override
  String get adminDirectoryEmpty =>
      'Dikhanay ke liye amlay ka koi account nahin hai.';

  @override
  String get adminClearFilters => 'Filter hatayen';

  @override
  String adminPageRange(int first, int last, int total) {
    return '$total mein se $first se $last';
  }

  @override
  String get adminPrevious => 'Pichla safha';

  @override
  String get adminNext => 'Agla safha';

  @override
  String get adminStaffMember => 'Amlay ka rukan';

  @override
  String get adminActions => 'Iqdamaat';

  @override
  String get adminDetails => 'Account ki tafseel';

  @override
  String get adminDeactivate => 'Ghair faal karen';

  @override
  String get adminName => 'Poora naam';

  @override
  String get adminNameRequired => 'Amlay ke rukan ka poora naam likhen.';

  @override
  String get adminRoleRequired => 'Amlay ka kirdar muntakhib karen.';

  @override
  String get adminSelectRole => 'Kirdar muntakhib karen';

  @override
  String get adminCreated => 'Amlay ka account ban gaya hai.';

  @override
  String get adminDuplicate =>
      'Is mobile number par pehlay hi aik account maujood hai.';

  @override
  String get adminInvalid => 'Tafseel check kar ke dobara koshish karen.';

  @override
  String get adminRestricted =>
      'Yeh safha kholnay ke liye faal admin account darkar hai.';

  @override
  String get adminMissing => 'Amlay ka yeh account nahin mila.';

  @override
  String get adminCannotDeactivate =>
      'Yeh account ghair faal nahin kiya ja sakta. Aap ka apna account aur aakhri faal admin ka account mehfooz hain.';

  @override
  String get adminCreatedAt => 'Bananay ki tareekh';

  @override
  String get adminDeactivatedAt => 'Ghair faal karnay ki tareekh';

  @override
  String get adminDeactivatedBy => 'Ghair faal karnay walay admin ki ID';

  @override
  String get adminDeactivateReason => 'Ghair faal karnay ki wajah';

  @override
  String get adminDeactivateTitle => 'Account ghair faal karen?';

  @override
  String get adminSessionWarning =>
      'Is rukan ke tamam jari session foran khatam ho jayen ge aur woh dobara sign in nahin kar saken ge.';

  @override
  String get adminReasonRequired =>
      'Yeh account ghair faal karnay ki wajah likhen.';

  @override
  String get adminConfirmDeactivate => 'Ghair faal karnay ki tasdeeq karen';

  @override
  String get adminDeactivated => 'Amlay ka account ghair faal ho gaya hai.';

  @override
  String get adminNoQueues => 'Jaizay ke liye koi fehrist dastiyab nahin';

  @override
  String get adminReviewApproval =>
      'Manzoor shuda fehristen yahan nazar aayen gi.';

  @override
  String get adminQueueUpdate =>
      'Dastiyab jaizon ki fehristen kholnay ke liye Safar update karen.';

  @override
  String get loginPhoneLabel => 'Mobile number';

  @override
  String get loginCodeLabel => 'Apne paighaam dekhein';

  @override
  String get loginCodeField => '6 hindson ka code';

  @override
  String get loginSending => 'Code bheja ja raha hai…';

  @override
  String get loginChecking => 'Code check ho raha hai…';

  @override
  String get loginResend => 'Code dobara bhejein';

  @override
  String get loginResent =>
      'Naya code bhej diya gaya hai. Naya wala code istemal karein.';

  @override
  String get onbSaving => 'Jawabat mehfooz kiye ja rahe hain…';

  @override
  String get gameComplete => 'Sargarmi mukammal hui';

  @override
  String get gameStopped => 'Sargarmi rok di gayi';

  @override
  String get gamePaused => 'Khel ruka hua hai';

  @override
  String get gamePause => 'Rokein';

  @override
  String get wordReplay => 'Lafz dobara sunein';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get comfortTitle => 'Aaram aur rasai';

  @override
  String get comfortCalmMode => 'Pursukoon rang';

  @override
  String get comfortCalmModeHelp =>
      'Halkay aur pursukoon card rang istemal karein.';

  @override
  String get comfortReducedMotion => 'Harkat kam karein';

  @override
  String get comfortReducedMotionHelp =>
      'Screen ki harkaat aur animations band karein.';

  @override
  String get comfortLargeText => 'Bara matn';

  @override
  String get comfortLargeTextHelp =>
      'Tamam screens par tehreer ka size bara karein.';

  @override
  String get comfortSound => 'Awaz on';

  @override
  String get comfortSoundHelp =>
      'Sunnay wali sargarmiyon mein bolay gaye alfaaz chalayein.';

  @override
  String get comfortSoundMutedNotice =>
      'Settings mein awaz band hai. Lafz sunnay ke liye awaz on karein.';

  @override
  String get comfortTurnSoundOn => 'Awaz on karein';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncSending => 'Mehfooz sargarmi bheji ja rahi hai…';

  @override
  String get syncClear => 'Is device par bhejne ke liye kuch baqi nahi hai.';

  @override
  String get syncHeld =>
      'Kuch sargarmi bheji nahi ja saki. Yeh ab bhi is device par mehfooz hai.';

  @override
  String get syncPending =>
      'Sargarmi is device par mehfooz hai aur bheje jane ka intezar hai.';

  @override
  String get syncNow => 'Abhi bhejein';

  @override
  String get syncUnavailable =>
      'Safar sargarmi bhej nahi saka. Yeh ab bhi is device par mehfooz hai.';

  @override
  String get syncStateSynced => 'Sync ho gaya';

  @override
  String get syncStateSaved => 'Device par mehfooz';

  @override
  String get syncStateWaiting => 'Sync ka intezar';

  @override
  String get syncStateSending => 'Bheja ja raha hai…';

  @override
  String get syncStateFailed => 'Sync nahi hua';

  @override
  String get syncStateHeld => 'Roka gaya';

  @override
  String syncPendingCount(int count) {
    return '$count mehfooz cheezein sync ka intezar kar rahi hain.';
  }

  @override
  String get syncAllDone => 'Tamam mehfooz nataij sync ho chuke hain.';

  @override
  String get reconnectAction => 'Dobara jurein';

  @override
  String get reconnectAndSync => 'Dobara jurein aur bhejein';

  @override
  String get reconnectAndSave => 'Dobara jurein aur mehfooz karein';

  @override
  String get reconnectAndStart => 'Dobara jurein aur shuru karein';

  @override
  String get offlineSetupSaved =>
      'Aap ke jawabat is device par mehfooz hain. Setup mukammal karne ke liye internet se jurein.';

  @override
  String get offlineStartNeeded =>
      'Nayi sargarmi shuru karne ke liye internet connection zaroori hai. Aap ki pesh raft mehfooz hai.';

  @override
  String get offlineResumeTitle => 'Is device par mehfooz sargarmi';

  @override
  String offlineResumeBody(String activity) {
    return 'Aap $activity offline jaari rakh sakte hain. Dobara jurne par nataij sync ho jayenge.';
  }

  @override
  String get offlineResumeButton => 'Mehfooz sargarmi jaari rakhein';

  @override
  String get todayStartFresh => 'Naye siray se shuru karein';

  @override
  String get loadingLabel => 'Load ho raha hai…';

  @override
  String get todayNext => 'Ab agli sargarmi';

  @override
  String get todayStartConflict =>
      'Yeh khel pehle se shuru ki gayi darkhwast se takra raha hai. Apne sarparast se madad lein.';

  @override
  String get todayPlan => 'Mashq ka mansooba';

  @override
  String get pondInstructions =>
      'Machhli nazar aaye to dabayein. Agar patta nazar aaye to agli tasveer ka intezar karein.';

  @override
  String get pondFish => 'Machhli';

  @override
  String get pondLeaf => 'Patta';

  @override
  String get wordInstructions =>
      'Angrezi mein aik lafz sunein, phir us se milti hui tasveer dabayein.';

  @override
  String get wordListen => 'Sunein';

  @override
  String get wordAudioError =>
      'Lafz sunai nahi de saka. Dobara koshish ke liye Sunein dabayein.';

  @override
  String get wordCat => 'Billi';

  @override
  String get wordBat => 'Chamgadar';

  @override
  String get wordCoat => 'Coat';

  @override
  String get wordGoat => 'Bakri';

  @override
  String get wordBear => 'Reechh';

  @override
  String get wordPear => 'Nashpati';

  @override
  String get wordChair => 'Kursi';

  @override
  String get wordHair => 'Baal';

  @override
  String get wordLight => 'Roshni';

  @override
  String get wordKite => 'Patang';

  @override
  String get viewProgress => 'Pesh raft dekhein';

  @override
  String get week1ProgressTitle => 'Pehle haftay ki pesh raft';

  @override
  String get week1NoDays => 'Abhi koi din mukammal nahi hua.';

  @override
  String week1Day(int day) {
    return 'Din $day';
  }

  @override
  String get week1Complete => 'Mukammal';

  @override
  String get week1NotComplete => 'Abhi mukammal nahi';

  @override
  String get progressNextTitle => 'Agla qadam';

  @override
  String progressNextWeek1(int day) {
    return 'Pehla hafta din $day ke sath jaari rakhein.';
  }

  @override
  String get progressNextPlan =>
      'Pehla hafta mukammal ho gaya. Mashq ke mansoobay ki sargarmiyan tayyar hain.';

  @override
  String progressNextRecheck(int sequence, int remaining) {
    return 'Jaiza $sequence ka waqt ho gaya hai. $remaining sargarmiyan baqi hain.';
  }

  @override
  String get progressOpenToday => 'Aaj ki sargarmiyan kholein';

  @override
  String progressDaysSummary(int completed, int total) {
    return '$total mein se $completed din mukammal';
  }

  @override
  String get progressFinishedActivities =>
      'Mukkamal ya filhaal chhori gayi sargarmiyan';

  @override
  String get progressSuggestedGames => 'Tajweez karda khel';

  @override
  String get progressNoGames => 'Abhi khelnay ke liye koi khel dastiyab nahi.';

  @override
  String get progressUpcomingActivities => 'Schedule mein doosri sargarmiyan';

  @override
  String get progressCurrentActivities => 'Maujooda sargarmiyan';

  @override
  String get progressOptionalPractice => 'Ikhtiyari mashq';

  @override
  String get progressPracticeAreas => 'Mashq ke shobay';

  @override
  String get progressPlanTitle => 'Mashq ka mansooba';

  @override
  String get progressPlanLocked =>
      'Pehle haftay ke tamam 7 din mukammal hone ke baad mashq ka mansooba khulega.';

  @override
  String get progressPlanEmpty =>
      'Is mansoobay mein abhi koi mashq ka shoba shamil nahi hai.';

  @override
  String get progressPlanUnavailable =>
      'Mashq ke mansoobay ki tafseelat abhi dastiyab nahi hain.';

  @override
  String get progressScheduleUnavailable =>
      'Aaj ki sargarmiyan abhi dastiyab nahi hain.';

  @override
  String get progressRecheckTitle => '6 hafton ka jaiza';

  @override
  String progressRecheckCount(int done, int remaining) {
    return '$done mukammal, $remaining baqi';
  }

  @override
  String get progressLoading => 'Pesh raft aur mansooba load ho raha hai…';

  @override
  String get todayLoading => 'Aaj ki sargarmiyan load ho rahi hain…';

  @override
  String todayNextWeek1(int day) {
    return 'Din $day mukammal karne ke liye aaj ki sargarmiyan khelein.';
  }

  @override
  String get todayNextPlan =>
      'Neeche di gayi kisi bhi mashq ki sargarmi chunein.';

  @override
  String get todayNextRecheck =>
      'Mashq ke mansoobay ko taza karne ke liye neeche di gayi jaizay ki sargarmiyan mukammal karein.';

  @override
  String get moduleFocusAttention => 'Tawajjuh aur yaksooi';

  @override
  String get moduleSpeechLanguage => 'Bol chaal aur zaban';

  @override
  String get moduleSocialEmotional => 'Samaji aur jazbati maharatein';

  @override
  String get moduleConfidenceBuilder => 'Khud aitemadi';

  @override
  String get moduleRoutineSensory => 'Mamool aur aaram';

  @override
  String get onbSchoolNotFound =>
      'Yeh school ab fehrist mein nahi hai. Koi aur chunein ya school ka naam likhein.';

  @override
  String get todayTitle => 'Aaj';

  @override
  String todayDayOfTotal(int day, int total) {
    return '$total mein se din $day';
  }

  @override
  String get todayRecheck => 'Jaizay ki sargarmiyan';

  @override
  String get todayNoActivities => 'Abhi khelnay ke liye koi sargarmi nahi hai.';

  @override
  String get todayReoffers => 'Chahein to dobara khelein';

  @override
  String get todayPlaceholder => 'Yeh sargarmi jald dastiyab hogi.';

  @override
  String get todayPlay => 'Khelein';

  @override
  String get todayContinue => 'Jaari rakhein';

  @override
  String get todayContinueActivity => 'Sargarmi jaari rakhein';

  @override
  String get todaySkip => 'Abhi chhor dein';

  @override
  String get todayFinish => 'Nashist khatam karein';

  @override
  String get todaySaved => 'Is aalay par mehfooz hai. Sync ka intezar hai.';

  @override
  String get todayMoodBefore => 'Khelnay se pehle kaisa mehsoos ho raha hai?';

  @override
  String get todayMoodAfter => 'Khelnay ke baad kaisa mehsoos ho raha hai?';

  @override
  String get todayMoodSkip => 'Sawal chhor dein';

  @override
  String get moodVeryLow => 'Bohat udaas';

  @override
  String get moodLow => 'Udaas';

  @override
  String get moodOkay => 'Theek';

  @override
  String get moodGood => 'Achha';

  @override
  String get moodVeryGood => 'Bohat achha';

  @override
  String get starsTitle => 'Taaray, baadal nahi';

  @override
  String get starsInstructions =>
      'Taaray ko chhuain. Baadal dikhay to intezar karein.';

  @override
  String get starsReady => 'Khel shuru karein';

  @override
  String get starsStop => 'Abhi ruk jayein';

  @override
  String get starsEffort => 'Koshish karnay ka shukriya!';

  @override
  String get starsStar => 'Taara';

  @override
  String get starsCloud => 'Baadal';

  @override
  String get starsWait => 'Tayyar ho jayein';

  @override
  String get starsStorageError =>
      'Jawab mehfooz nahi ho saka. Dobara koshish karein.';

  @override
  String get todayDone => 'Abhi ke liye mukammal';

  @override
  String get todayBack => 'Sargarmiyon par wapas jayein';

  @override
  String get activitySensory => 'Aaram ki tarteebat';

  @override
  String get activityWhichWord => 'Kaun sa lafz?';

  @override
  String get activityPond => 'Talaab dekhein';

  @override
  String get activityFollow => 'Hidayaat par amal karein';

  @override
  String get activityCopy => 'Naqsh dohrayein';

  @override
  String get activityStory => 'Kahani aur sawalaat';

  @override
  String get activityRead => 'Parhein aur jawab dein';

  @override
  String get activitySpeak => 'Yeh jumla bolein';

  @override
  String get activityPicture => 'Tasveer ka naam batayein';

  @override
  String get activityRetell => 'Kahani dobara sunayein';

  @override
  String get activityFeel => 'Unhein kaisa lag raha hai?';

  @override
  String get activityWhat => 'Aap kya karein ge?';

  @override
  String get activityOops => 'Phir koshish karein';

  @override
  String get activityLevel => 'Darja chunein';

  @override
  String get activityAbout => 'Meray baaray mein';

  @override
  String get appTitle => 'Safar';

  @override
  String get languageLabel => 'Zabaan';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUrdu => 'اردو';

  @override
  String get languageRomanUrdu => 'Roman Urdu';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get loginPhonePrompt => 'Aap ka phone number';

  @override
  String get loginPhoneInvalid =>
      'Meharbani kar ke Pakistani mobile number likhein, jaise 0300 1234567.';

  @override
  String get loginSendCode => 'Mujhe code bhejein';

  @override
  String loginCodePrompt(String phone) {
    return 'Woh 6 hindson ka code likhein jo humne $phone par bheja hai';
  }

  @override
  String get loginCodeInvalid => 'Code 6 hindson ka hota hai.';

  @override
  String get loginVerify => 'Sign in karein';

  @override
  String get loginChangeNumber => 'Doosra number istemal karein';

  @override
  String get loginWrongCode =>
      'Yeh code nahin chala. Meharbani kar ke dekh kar dobara likhein.';

  @override
  String get loginTooManyRequests =>
      'Bohat zyada code maange gaye hain. Thori der intezar kar ke dobara koshish karein.';

  @override
  String loginDevCode(String code) {
    return 'Development code: $code';
  }

  @override
  String get errorNoConnection =>
      'Abhi Safar se rabta nahin ho pa raha. Internet dekh kar dobara koshish karein.';

  @override
  String get errorGeneric => 'Kuch garbar ho gayi. Dobara koshish karein.';

  @override
  String get homeSignedIn => 'Aap sign in ho gaye hain.';

  @override
  String get signOut => 'Sign out';

  @override
  String get debugQueueTitle => 'Event queue (debug)';

  @override
  String debugQueuePending(int count) {
    return 'Bhejne ke muntazir: $count';
  }

  @override
  String debugQueueParked(int count) {
    return 'Roke gaye (server ne nahin liye): $count';
  }

  @override
  String debugLastSync(String result) {
    return 'Aakhri sync: $result';
  }

  @override
  String get debugNever => 'abhi nahin';

  @override
  String get debugSyncNow => 'Abhi sync karein';

  @override
  String get debugChildId => 'Bachay ki ID';

  @override
  String get debugAddTestEvents => '3 test events shamil karein';

  @override
  String get debugOpenQueue => 'Event queue';

  @override
  String onbProgress(int current, int total) {
    return 'Sawal $current / $total';
  }

  @override
  String get onbBack => 'Wapas';

  @override
  String get onbNext => 'Aagay';

  @override
  String get onbSkip => 'Chhor dein';

  @override
  String get onbSubmit => 'Mehfooz karein aur mukammal karein';

  @override
  String get onbAddChildTitle => 'Bacha shamil karein';

  @override
  String get onbOptionsFailed =>
      'Abhi intikhab load nahin ho rahe. Internet dekh lein.';

  @override
  String get tryAgain => 'Dobara koshish karein';

  @override
  String get onbChoiceRequired => 'Meharbani kar ke aik chunein.';

  @override
  String get onbConsentTitle => 'Shuru karne se pehle';

  @override
  String get onbConsentIntro =>
      'Safar aap ke jawabat se aap ke bachay ke liye sargarmiyan chunta hai. Aap mehfooz karne se pehle apne intikhab dekh sakte hain.';

  @override
  String get onbConsentTerms =>
      'Main Safar ki sharait-e-istemal aur raazdari ke notice se muttafiq hoon';

  @override
  String get onbConsentTermsHelp =>
      'Zaroori hai. Aap ke bachay ki maloomat mehfooz rakhi jati hain aur aap ki ijazat ke baghair kisi ko nahin di jatin.';

  @override
  String get onbConsentAudio => 'Awaz ki recording';

  @override
  String get onbConsentAudioHelp =>
      'Kuch sargarmiyon mein bachay ko bolna hota hai. Kya Safar yeh recording rakh sakta hai? Agar aap mana karein to bacha baqi sab kuch phir bhi khel sakta hai.';

  @override
  String get onbConsentVideo => 'Video';

  @override
  String get onbConsentVideoHelp =>
      'Kya Safar camera wali sargarmiyon ki mukhtasar videos rakh sakta hai? Aap mana kar sakte hain.';

  @override
  String get onbConsentTeacher => 'Ustad ke sath share karein';

  @override
  String get onbConsentTeacherHelp =>
      'Jis ustad ko aap dawat dein, woh dekh sake ke aap ka bacha kaisa kar raha hai. Ustad aap baad mein chunein ge.';

  @override
  String get onbConsentTermsRequired =>
      'Aagay barhne ke liye meharbani kar ke sharait se ittifaq karein.';

  @override
  String get onbGuardianTitle => 'Aap ke baare mein';

  @override
  String get onbGuardianName => 'Aap ka naam';

  @override
  String get onbGuardianRelationship => 'Aap bachay ke kya lagte hain?';

  @override
  String get onbGuardianNameRequired => 'Meharbani kar ke apna naam likhein.';

  @override
  String get relMother => 'Walida';

  @override
  String get relFather => 'Walid';

  @override
  String get relGuardian => 'Sarparast';

  @override
  String get relTeacher => 'Ustad';

  @override
  String get onbChildNameTitle =>
      'Aap ke bachay ka naam ya pyaar ka naam kya hai?';

  @override
  String get onbChildNameRequired =>
      'Meharbani kar ke naam ya pyaar ka naam likhein.';

  @override
  String get onbDobTitle => 'Aap ka bacha kab paida hua?';

  @override
  String get onbDobHelp =>
      'Safar 5 se 12 saal ke bachon ke liye banaya gaya hai.';

  @override
  String get onbDobPick => 'Tareekh chunein';

  @override
  String get onbDobChange => 'Tareekh badlein';

  @override
  String get onbDobRequired => 'Meharbani kar ke tareekh-e-paidaish chunein.';

  @override
  String get onbDobOutOfRange =>
      'Safar 5 se 12 saal ke bachon ke liye hai, is liye yeh tareekh istemal nahin ho sakti. Meharbani kar ke dekh lein.';

  @override
  String get onbAreaTitle => 'Aap kahan rehte hain?';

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
  String get areaOther => 'Kahin aur';

  @override
  String get onbSchoolingTitle => 'Kya aap ka bacha school jata hai?';

  @override
  String get schoolingSchool => 'Ji haan, school jata hai';

  @override
  String get schoolingHome => 'Nahin, ghar par parhta hai';

  @override
  String get onbSchoolTitle => 'Kaun sa school?';

  @override
  String get onbSchoolSearch => 'School ka naam likh kar talash karein';

  @override
  String get onbSchoolNoResults => 'Is naam ka koi school nahin mila.';

  @override
  String get onbSchoolNotListed => 'Mere bachay ka school list mein nahin hai';

  @override
  String get onbSchoolBackToSearch => 'List mein talash karein';

  @override
  String get onbSchoolNewName => 'School ka naam';

  @override
  String get onbSchoolRequired =>
      'Meharbani kar ke school chunein ya us ka naam likhein.';

  @override
  String get onbGradeTitle => 'Aap ka bacha kis jamaat mein hai?';

  @override
  String get gradePlaygroup => 'Playgroup';

  @override
  String get gradeNursery => 'Nursery';

  @override
  String get gradePrep => 'Prep';

  @override
  String gradeClass(String number) {
    return 'Jamaat $number';
  }

  @override
  String get onbLanguagesTitle => 'Ghar mein kaun si zabanein boli jati hain?';

  @override
  String get onbLanguagesHelp => 'Jitni bhi hon, sab chunein.';

  @override
  String get onbLanguagesRequired => 'Meharbani kar ke kam az kam aik chunein.';

  @override
  String get langUrdu => 'Urdu';

  @override
  String get langEnglish => 'Angrezi';

  @override
  String get langPunjabi => 'Punjabi';

  @override
  String get langPashto => 'Pashto';

  @override
  String get langSindhi => 'Sindhi';

  @override
  String get langOther => 'Koi aur zaban';

  @override
  String get onbGenderTitle => 'Aap ka bacha';

  @override
  String get onbOptionalHelp => 'Aap yeh sawal chhor sakte hain.';

  @override
  String get genderMale => 'Larka';

  @override
  String get genderFemale => 'Larki';

  @override
  String get genderOther => 'Deegar';

  @override
  String get genderPreferNot => 'Nahin batana chahte';

  @override
  String get onbAvatarTitle => 'Apne bachay ke liye aik tasveer chunein';

  @override
  String get onbAvatarHelp =>
      'Bacha isay baad mein khud chun ya badal sakta hai.';

  @override
  String get avatarFox => 'Lomri';

  @override
  String get avatarOwl => 'Ullu';

  @override
  String get avatarPanda => 'Panda';

  @override
  String get avatarRobot => 'Robot';

  @override
  String get avatarStar => 'Sitara';

  @override
  String get onbReviewTitle => 'Apne jawabat dekh lein';

  @override
  String get onbReviewEdit => 'Badlein';

  @override
  String get onbReviewPhone => 'Aap ka phone';

  @override
  String get onbReviewConsent => 'Ijazatein';

  @override
  String get onbReviewGuardian => 'Aap';

  @override
  String get onbReviewChild => 'Bacha';

  @override
  String get onbReviewDob => 'Tareekh-e-paidaish';

  @override
  String get onbReviewArea => 'Ilaqa';

  @override
  String get onbReviewSchooling => 'School';

  @override
  String get onbReviewGrade => 'Jamaat';

  @override
  String get onbReviewLanguages => 'Ghar ki zabanein';

  @override
  String get onbReviewGender => 'Jins';

  @override
  String get onbReviewAvatar => 'Tasveer';

  @override
  String get onbNotGiven => 'Nahin bataya';

  @override
  String get onbYes => 'Haan';

  @override
  String get onbNo => 'Nahin';

  @override
  String onbConsentSummary(
    String terms,
    String audio,
    String video,
    String teacher,
  ) {
    return 'Sharait: $terms. Awaz: $audio. Video: $video. Ustad: $teacher.';
  }

  @override
  String get onbSubmitNeedsLook => 'Kuch jawabat dobara dekhne hain.';

  @override
  String get pickerTitle => 'Kaun khel raha hai?';

  @override
  String get pickerAddChild => 'Bacha shamil karein';

  @override
  String get pickerResumeChild => 'Bacha shamil karna jaari rakhein';

  @override
  String get onbDraftRestored =>
      'Aap ka mehfooz setup draft bahal ho gaya hai.';

  @override
  String get onbDiscardDraft => 'Naye siray se shuru karein';

  @override
  String get onbReloadOptions => 'Ikhtiyarat dobara load karein';

  @override
  String get editProfileTitle => 'Profile mein tarmeem';

  @override
  String get editProfileButton => 'Tarmeem karein';

  @override
  String get editProfileSave => 'Tabdeeliyan mehfooz karein';

  @override
  String get editProfileSaved => 'Profile update ho gaya.';

  @override
  String get editConsentSection => 'Ijazatein update karein';

  @override
  String get editConsentHelp =>
      'Sirf tab chunein jab aap nayi ijazatein mehfooz karna chahein.';

  @override
  String get accessChangedError =>
      'Is bachay tak aap ki rasai tabdeel ho gayi hai. Taza karne ke liye bachon ki fehrist par wapas jayein.';

  @override
  String get accessRoleError =>
      'Yeh account bachon ki fehrist nahi khol sakta. Sign out karein ya apna kirdar check karein.';

  @override
  String get returnToChildren => 'Bachon ki fehrist par wapas jayein';

  @override
  String ageBand(String from, String to) {
    return 'Umar $from se $to';
  }

  @override
  String homePlaying(String name) {
    return '$name khel raha hai';
  }

  @override
  String get homeChangeChild => 'Bacha badlein';

  @override
  String get dashboardRoleUnavailable =>
      'Hum aap ke account ki tasdeeq nahi kar sakay. Internet se jur kar dobara koshish karein.';

  @override
  String get dashboardTeacher => 'Ustaad';

  @override
  String get dashboardTherapist => 'Mualij';

  @override
  String get dashboardAdmin => 'Muntazim';

  @override
  String get dashboardAdminLanding =>
      'Aap Safar mein muntazim ke taur par sign in hain.';

  @override
  String get dashboardAccessChanged =>
      'Rasai badal gayi hai. Dastiyab maloomat ke liye dobara dekhein.';

  @override
  String get dashboardNoChildren =>
      'Abhi kisi bachay tak aap ko rasai nahi di gayi.';

  @override
  String get dashboardRefresh => 'Dobara dekhein';

  @override
  String get dashboardLastOpened => 'Aakhri baar khola gaya';

  @override
  String get dashboardAssignments => 'Di gayi mashq';

  @override
  String get dashboardReview => 'Mashq ka jaiza';

  @override
  String get dashboardAssign => 'Khel tajweez karein';

  @override
  String get dashboardNoAssignments => 'Abhi koi khel tajweez nahi kiya gaya.';

  @override
  String get dashboardAssigned => 'Khelnay ke liye tayyar';

  @override
  String get dashboardGame => 'Khel';

  @override
  String get dashboardDueDate => 'Aakhri tareekh';

  @override
  String get dashboardDueOptional => 'Aakhri tareekh shamil karein (ikhtiyari)';

  @override
  String get dashboardClearDate => 'Tareekh hatayein';

  @override
  String get dashboardCancel => 'Mansookh karein';

  @override
  String get dashboardBaseline => 'Ibtidai karkardagi';

  @override
  String get dashboardLatestRecheck => 'Taza tareen jaiza';

  @override
  String get dashboardNoScores => 'Is jaizay ke nataij dastiyab nahi hain.';

  @override
  String get dashboardNoRecheck => 'Abhi dobara jaiza nahi hua.';

  @override
  String get dashboardOverride => 'Mashq ka mansooba badlein';

  @override
  String get dashboardPlanHistory => 'Mansoobon ka record';

  @override
  String dashboardPlanVersion(int version) {
    return 'Version $version';
  }

  @override
  String get dashboardWeightsHint =>
      'Har shamil shobay ka hissa darj karein. Kul feesad 100 hona chahiye.';

  @override
  String get dashboardReason => 'Tabdeeli ki wajah';

  @override
  String get dashboardReasonRequired =>
      'Mehfooz karnay se pehlay wajah likhein.';

  @override
  String get dashboardSave => 'Mehfooz karein';

  @override
  String get dashboardSharing => 'Rasai ki shirakat';

  @override
  String get dashboardGrant => 'Rasai dein';

  @override
  String get dashboardNoShares => 'Abhi amlay ko rasai nahi di gayi.';

  @override
  String get dashboardRevoke => 'Rasai khatam karein';

  @override
  String get dashboardRevokeConfirm =>
      'Is bachay tak is shakhs ki rasai khatam karein?';

  @override
  String get dashboardRestoreConfirm =>
      'Is bachay tak is shakhs ko dobara rasai dein?';

  @override
  String get dashboardRevoked => 'Rasai khatam';

  @override
  String get dashboardAccessOn => 'Rasai faal';

  @override
  String get dashboardAccessPaused => 'Rasai dastiyab nahi';

  @override
  String get dashboardStaffPhone => 'Amlay ke fard ka registered number';

  @override
  String get dashboardStaffNotFound =>
      'Is number aur kirdar se koi faal account nahi mila.';

  @override
  String get dashboardTeacherConsentOff =>
      'Pehlay bachay ki razamandi ki settings mein ustaad ke liye shirakat on karein.';

  @override
  String get dashboardSharingConsent => 'Razamandi ki settings badlein';

  @override
  String get dashboardPlayNext => 'Agla khel';

  @override
  String get dashboardRecent => 'Halia sargarmiyan';

  @override
  String get dashboardNoRecent => 'Abhi koi mukammal sargarmi mojood nahi.';

  @override
  String get skillAttention => 'Tawajjoh barqarar rakhna';

  @override
  String get skillPause => 'Rukna aur intezar karna';

  @override
  String get skillRemember => 'Marahil yaad rakhna';

  @override
  String get skillListen => 'Sun kar samajhna';

  @override
  String get skillRead => 'Parh kar samajhna';

  @override
  String get skillSounds => 'Awazon ka farq sunna';

  @override
  String get skillFeelings => 'Jazbaat pehchanna';

  @override
  String get skillChoices => 'Doosron ke saath faislay karna';

  @override
  String get skillKeepTrying => 'Koshish jari rakhna';

  @override
  String get skillSpeak => 'Awazein ada karna';

  @override
  String get skillExpress => 'Khayalat ka izhar';

  @override
  String get skillConversation => 'Baat cheet mein baari lena';

  @override
  String get copyPatternInstructions =>
      'Blocks ko aik aik kar ke roshan hotay dekhein. Phir unhi blocks ko isi tarteeb se dabayein.';

  @override
  String get copyPatternWatch => 'Tarteeb dekhein...';

  @override
  String get copyPatternTap =>
      'Ab aap ki baari! Blocks ko isi tarteeb se dabayein.';

  @override
  String copyPatternRound(int current, int total) {
    return 'Pattern $current of $total';
  }

  @override
  String copyPatternProgress(int tapped, int total) {
    return '$total mein se $tapped dabayay';
  }

  @override
  String copyPatternBlockLabel(int number) {
    return 'Block $number';
  }

  @override
  String get teacherClassesTitle => 'Classes';

  @override
  String get teacherSharedLearnersTitle => 'Share kiye gaye bachay';

  @override
  String get teacherCreateClass => 'Class banayein';

  @override
  String get teacherClassNameHint => 'Class ka naam (maslan: Grade 2 Morning)';

  @override
  String get teacherClassNameRequired => 'Barah-e-karam class ka naam likhein.';

  @override
  String get teacherNoClasses =>
      'Abhi koi class nahi hai. Bachon ko munazzam karne aur aik saath khel tajweez karne ke liye class banayein.';

  @override
  String teacherClassEligibleCount(int count) {
    return 'Faal bachay: $count';
  }

  @override
  String teacherClassUnavailableCount(int count) {
    return 'Dastiyab nahi: $count';
  }

  @override
  String get teacherAddLearner => 'Bacha shamil karein';

  @override
  String get teacherNoMoreLearners =>
      'Tamam share kiye gaye bachay pehlay se is class mein shamil hain.';

  @override
  String get teacherAssignToClass => 'Class ko khel dein';

  @override
  String get teacherSelectLearners => 'Bachay chunein';

  @override
  String get teacherSelectOneLearner => 'Kam az kam aik bacha chunein.';

  @override
  String get teacherClassNoLearners =>
      'Is class mein abhi koi bacha nahi hai. Woh bachay shamil karein jin tak aap ko rasai di gayi hai.';

  @override
  String get teacherLearnerUnavailableTitle => 'Bachay tak rasai dastiyab nahi';

  @override
  String get teacherLearnerUnavailableBody =>
      'Is bachay ki shirakat rok di gayi ya khatam kar di gayi hai. Niji tafseelat nahi dikhayi jati.';

  @override
  String get teacherRemoveFromClass => 'Class se hatayein';

  @override
  String get teacherRemoveLearnerConfirm => 'Is bachay ko class se hatayein?';

  @override
  String teacherAssignedSummary(int count) {
    return 'Mehfooz assignments: $count';
  }

  @override
  String get teacherAssignedAlreadySent =>
      'Yeh group assignment pehlay hi mehfooz ho chuki hai.';

  @override
  String get historyTitle => 'Seekhnay ka record';

  @override
  String get historyLoading => 'Seekhnay ka record load ho raha hai...';

  @override
  String get historyFilterAll => 'Tamam waqt';

  @override
  String get historyFilter7Days => 'Pichlay 7 din';

  @override
  String get historyFilter30Days => 'Pichlay 30 din';

  @override
  String get historyEmptyAll =>
      'Abhi koi sargarmi mehfooz nahi hui. Mukammal, chhoray gaye, aur assign kiye gaye khel yahan nazar aayenge.';

  @override
  String get historyEmptyRange =>
      'Is muddat mein koi sargarmi mojood nahi. Zyada waqt ka filter chunein.';

  @override
  String historyCompletedDaysList(String days) {
    return 'Mukammal Hafta 1 ke din: $days';
  }

  @override
  String get historyNextHeading => 'Aagay kya mashq karein';

  @override
  String historyNextAssigned(String games) {
    return 'Ustaad ke diye gaye khel: $games';
  }

  @override
  String historyNextPlanFocus(String areas) {
    return 'Mojooda tawajjoh ke shobay: $areas';
  }

  @override
  String get historyBaselineRecorded =>
      'Hafta 1 se ibtidai nuqta mehfooz ho chuka hai. Aainda jaizay sirf aap ke bachay ke apnay ibtidai nuqtay se muwazna karte hain.';

  @override
  String historyBaselineRecheckNote(int steady, int total) {
    return 'Bachay ke apnay ibtidai nuqtay ke muqablay mein $total mein se $steady shobay mustehkam ya behtar ho rahay hain.';
  }

  @override
  String get historyCategoryWeek1 => 'Hafta 1';

  @override
  String historyCategoryWeek1Day(int day) {
    return 'Hafta 1 · Din $day';
  }

  @override
  String get historyCategoryAssigned => 'Di gayi mashq';

  @override
  String get historyCategoryPractice => 'Mashq';

  @override
  String historyCategoryRecheck(int number) {
    return 'Jaiza $number';
  }

  @override
  String get historyStatusCompleted => 'Mukammal';

  @override
  String get historyStatusSkipped => 'Chhora gaya';

  @override
  String get historyStatusStopped => 'Jaldi roka gaya';

  @override
  String get historyStatusAssigned => 'Assigned';

  @override
  String get historyDescStars =>
      'Tawajjoh barqarar rakhnay aur tap karnay se pehlay ruknay ki mashq ki.';

  @override
  String get historyDescPond =>
      'Pursukoon andaz mein dekhnay aur hadaf pehchannay ki mashq ki.';

  @override
  String get historyDescWhichWord =>
      'Miltay jultay alfaaz ko ghaur se sunnay ki mashq ki.';

  @override
  String get historyDescCopyPattern =>
      'Blocks ki tarteeb yaad rakhnay aur dohranay ki mashq ki.';

  @override
  String get historyDescSensory =>
      'Aaram deh awaz, rang aur raftaar ki settings chunein.';

  @override
  String get historyDescDefault =>
      'Safar mein rozmarra seekhnay ki maharaton ki mashq ki.';

  @override
  String get adminTabStaff => 'Amlay ki fehrist';

  @override
  String get adminTabReviews => 'Jaiza qataar';

  @override
  String get adminAddStaff => 'Amlay ka fard shamil karein';

  @override
  String get adminStaffNameHint => 'Poora naam (maslan: Demo Teacher Two)';

  @override
  String get adminStaffNameRequired => 'Barah-e-karam naam darj karein.';

  @override
  String get adminStaffPhoneHint => 'Phone number (maslan: +923001234567)';

  @override
  String get adminStaffPhoneRequired =>
      'Barah-e-karam durust phone number darj karein.';

  @override
  String get adminStaffPhoneExists =>
      'Is phone number par pehlay se account mojood hai.';

  @override
  String get adminFilterAll => 'Sab';

  @override
  String get adminFilterActive => 'Faal';

  @override
  String get adminFilterDeactivated => 'Ghair faal';

  @override
  String get adminStatusActive => 'Faal';

  @override
  String get adminStatusDeactivated => 'Ghair faal';

  @override
  String get adminDeactivateConfirm =>
      'Is account ko ghair faal karne se tamam mojooda sessions foran khatam ho jayenge aur aainda sign-in band ho jayega.';

  @override
  String get adminDeactivateReasonHint => 'Ghair faal karne ki wajah';

  @override
  String get adminDeactivateReasonRequired =>
      'Ghair faal karne se pehlay wajah likhein.';

  @override
  String get adminAuditTitle => 'Account audit record';

  @override
  String get adminAuditButton => 'Audit record';

  @override
  String get adminAuditCreated => 'Account banaya gaya';

  @override
  String get adminAuditDeactivated => 'Account ghair faal kiya gaya';

  @override
  String get adminAuditEmpty => 'Abhi koi audit record mojood nahi.';

  @override
  String get adminLoadMore => 'Mazeed load karein';

  @override
  String get adminQueueSafety => 'Hifazati isharay';

  @override
  String get adminQueueSupport => 'Muawanat ki ittila\'at';

  @override
  String get adminStatusOpen => 'Khula';

  @override
  String get adminStatusReviewed => 'Jaiza liya gaya';

  @override
  String get adminStatusReferred => 'Hawala diya gaya';

  @override
  String get adminStatusDismissed => 'Kharij kiya gaya';

  @override
  String get adminStatusPending => 'Jaizay ke muntazir';

  @override
  String get adminStatusConfirmed => 'Tasdeeq shuda';

  @override
  String get adminNoReviewItems => 'Is waqt is qataar mein koi item nahi hai.';

  @override
  String get adminReviewActionTitle => 'Jaiza karrawai ki tasdeeq';

  @override
  String get adminReviewNoteHint => 'Ikhtiyari jaiza note';

  @override
  String get adminReviewMarkReviewed => 'Jaiza mukammal';

  @override
  String get adminReviewMarkReferred => 'Hawala dein';

  @override
  String get adminReviewMarkDismissed => 'Kharij karein';

  @override
  String get adminReviewConfirmSignal => 'Tasdeeq karein';

  @override
  String get adminReviewSignalPrompt =>
      'Kya is muawanat ki ittila ki haisiyat tabdeel karein? Yeh karrawai aap ke muntazim account ke saath mehfooz hogi.';

  @override
  String adminChildRef(String id) {
    return 'Bachay ka ID: $id';
  }

  @override
  String get adminTabAudit => 'Rasai ki tareekh';

  @override
  String get adminTabContent => 'Mawad ka jaiza';

  @override
  String get auditStaffId => 'Amlay ki ID';

  @override
  String get auditApply => 'Filter lagayen';

  @override
  String get auditActionGrant => 'Rasai di gayi';

  @override
  String get auditActionRevoke => 'Rasai khatam ki gayi';

  @override
  String get auditActionStaffCreated => 'Amla shamil kiya gaya';

  @override
  String get auditActionStaffDeactivated => 'Amla ghair faal kiya gaya';

  @override
  String get auditActionChildAccess => 'Bachay tak rasai';

  @override
  String get auditOutcomeGranted => 'Manzoor';

  @override
  String get auditOutcomeDenied => 'Mustarad';

  @override
  String get auditOutcomeRecorded => 'Mehfooz';

  @override
  String get auditFilterFromDate => 'Shuru ki tareekh';

  @override
  String get auditFilterToDate => 'Aakhri tareekh';

  @override
  String get auditClearFilters => 'Filters saaf karein';

  @override
  String get auditNoEvents => 'In filters ke mutabiq koi audit record nahi.';

  @override
  String get auditDetailTitle => 'Audit record ki tafseel';

  @override
  String auditActorLabel(String name) {
    return 'Karrawai kuninda: $name';
  }

  @override
  String auditTargetLabel(String name) {
    return 'Mutalliqa fard: $name';
  }

  @override
  String get contentNewDraft => 'Naya draft version';

  @override
  String get contentVersionHint => 'Version (maslan: 2026.12.2)';

  @override
  String get contentVersionRequired => '2026.12.2 jaisa version likhein.';

  @override
  String get contentVersionExists =>
      'Is sargarmi ke liye yeh version pehlay se mojood hai.';

  @override
  String get contentStatusDraft => 'Draft';

  @override
  String get contentStatusApproved => 'Manzoor shuda';

  @override
  String get contentStatusPublished => 'Shaya shuda';

  @override
  String get contentSourceBuiltin => 'Bunyadi';

  @override
  String get contentLocalesReady => 'Manzoor shuda zubanein tayyar';

  @override
  String get contentLocalesMissing => 'Manzoor shuda zubanein namukammal';

  @override
  String get contentAssetsReady => 'Assets tayyar';

  @override
  String get contentAssetsMissing => 'Assets namukammal';

  @override
  String get contentApproveButton => 'Manzoor karein';

  @override
  String get contentApproveTitle => 'Mawad ka draft manzoor karein';

  @override
  String get contentApproveNoteHint => 'Manzoori ka jaiza note';

  @override
  String get contentApproveNoteRequired =>
      'Mehfooz karnay se pehlay manzoori ka note likhein.';

  @override
  String get contentPublishButton => 'Shaya karein';

  @override
  String get contentPublishTitle => 'Mawad ka version shaya karein';

  @override
  String get contentPublishConfirm =>
      'Kya yeh manzoor shuda version shaya karein? Nayi mashqein is version par chalengi jabke jaari mashqein apnay asal version par rahengi.';

  @override
  String get contentNoVersions =>
      'Is filter ke mutabiq koi version mojood nahi.';

  @override
  String get calendarCancelled =>
      'Yeh kaam mansookh ho chuka hai aur badla nahin ja sakta.';

  @override
  String get calendarCompleted => 'Mukammal kaam badla nahin ja sakta.';

  @override
  String get calendarRevoked =>
      'Is bachay ke liye ustaad ki rasai wapas le li gayi hai.';

  @override
  String get teacherCalendarTitle => 'Calendar aur follow-ups';

  @override
  String get teacherCoverageTitle => 'Mashq ki takmeel';

  @override
  String get teacherBucketUpcoming => 'Aanay wali';

  @override
  String get teacherBucketPastDue => 'Tareekh guzar gayi';

  @override
  String get teacherBucketCompleted => 'Mukammal';

  @override
  String get teacherBucketCancelled => 'Mansookh';

  @override
  String get teacherNoAssignmentsInBucket =>
      'Is fehrist mein abhi koi mashq mojood nahi.';

  @override
  String get teacherRescheduleButton => 'Tareekh badlein';

  @override
  String get teacherRescheduleTitle => 'Aakhri tareekh tabdeel karein';

  @override
  String get teacherRescheduleNoteHint => 'Is tabdeeli ke liye ikhtiyari note';

  @override
  String get teacherCancelAssignmentButton => 'Mansookh karein';

  @override
  String get teacherCancelAssignmentTitle => 'Mashq mansookh karein';

  @override
  String get teacherCancelAssignmentConfirm =>
      'Kya yeh pending mashq mansookh karein? Yeh bachay ki active fehrist se hat jayegi jabke history aur Hafta 1 mehfooz rahenge.';

  @override
  String get teacherClearDueDate => 'Aakhri tareekh hatayein';

  @override
  String teacherAssignmentHistoryCount(int count) {
    return '$count tabdeeli mehfooz';
  }

  @override
  String teacherCoverageProgress(int completed, int assigned) {
    return '$assigned mein se $completed mukammal';
  }

  @override
  String teacherCoveragePendingCount(int count) {
    return '$count baqi';
  }

  @override
  String teacherCoveragePastDueCount(int count) {
    return '$count taakhir ka shikar';
  }

  @override
  String get teacherCoverageAllClasses => 'Tamam classes';

  @override
  String get teacherCoverageAllGames => 'Tamam khel';

  @override
  String get teacherCoverageByGame => 'Khel ke lehaz se';

  @override
  String get teacherCoverageFollowUps => 'Follow-up darkar hai';

  @override
  String get teacherCoverageNoData =>
      'In filters ke mutabiq koi ehl mashq mojood nahi.';

  @override
  String get teacherCoverageAllCaughtUp =>
      'In filters ke liye koi baqi follow-up nahi.';

  @override
  String get therapistTabReview => 'Pesh raft aur plan';

  @override
  String get therapistTabGoals => 'Ahdaf aur follow-ups';

  @override
  String get therapistTabNotes => 'Mashq ke notes';

  @override
  String get therapistAddGoal => 'Seekhnay ka hadaf shamil karein';

  @override
  String get therapistGoalTitleHint => 'Seekhnay ka hadaf likhein';

  @override
  String get therapistGoalTitleRequired =>
      'Mehfooz karnay se pehlay seekhnay ka hadaf likhein.';

  @override
  String get therapistGoalSuggestedGame => 'Tajweez karda khel (ikhtiyari)';

  @override
  String get therapistGoalNoGame => 'Koi khaas khel nahi';

  @override
  String get therapistGoalFollowUpOptional =>
      'Follow-up ki tareekh (ikhtiyari)';

  @override
  String get therapistGoalNoteHint => 'Ikhtiyari note';

  @override
  String therapistGoalFollowUpLabel(String date) {
    return 'Follow-up: $date';
  }

  @override
  String get therapistGoalDue => 'Follow-up ka waqt aa gaya';

  @override
  String therapistGoalUpdatedBy(String name) {
    return 'Aakhri tabdeeli: $name';
  }

  @override
  String get therapistGoalMarkReviewed => 'Jaiza mukammal karein';

  @override
  String get therapistGoalReopen => 'Dobara kholein';

  @override
  String get therapistGoalHistoryTitle => 'Hadaf ki tareekh';

  @override
  String get therapistGoalHistoryButton => 'Tareekh';

  @override
  String get therapistGoalNoItems =>
      'Is fehrist mein abhi koi hadaf mojood nahi.';

  @override
  String get therapistGoalActionCreated => 'Hadaf banaya gaya';

  @override
  String get therapistGoalActionUpdated => 'Hadaf update hua';

  @override
  String get therapistGoalActionReviewed => 'Jaiza mukammal hua';

  @override
  String get therapistGoalActionReopened => 'Hadaf dobara khola gaya';

  @override
  String get therapistNewNote => 'Naya mashqi note';

  @override
  String get therapistEditDraft => 'Draft tabdeel karein';

  @override
  String get therapistNoteStatusDraft => 'Draft (niji)';

  @override
  String get therapistNoteStatusShared => 'Sarparast ke sath share shuda';

  @override
  String get therapistNoteFilterDrafts => 'Drafts';

  @override
  String get therapistNoteFilterShared => 'Share shuda';

  @override
  String get therapistNoteActivityOptional => 'Mutalliqa sargarmi (ikhtiyari)';

  @override
  String get therapistNoteWhatHelpedLabel => 'Kis cheez se madad mili';

  @override
  String get therapistNoteWhatHelpedHint =>
      'Likhein ke mashq ke dauran bachay ko kis baat se madad mili';

  @override
  String get therapistNoteTryNextLabel => 'Agli baar kya aazmayein';

  @override
  String get therapistNoteTryNextHint =>
      'Ghar par aazmanay ke liye aasan agla qadam likhein';

  @override
  String get therapistNoteFieldsRequired => 'Dono khanay pur karein.';

  @override
  String get therapistNotePreviewShare => 'Preview aur share';

  @override
  String get therapistNotePreviewTitle => 'Sarparast ke liye preview';

  @override
  String get therapistNotePreviewIntro =>
      'Bachay ke sarparast ko yeh note Learning history mein bilkul isi tarah nazar aayega. Share honay ke baad is mein tabdeeli nahi ho sakay gi.';

  @override
  String get therapistNoteConfirmShare => 'Sarparast ke sath share karein';

  @override
  String get therapistNoteNoItems =>
      'Is fehrist mein abhi koi note mojood nahi.';

  @override
  String get guardianSharedNotesHeading => 'Care team ki janib se notes';

  @override
  String guardianSharedNoteBy(String name, String date) {
    return '$name ki janib se share kiya gaya · $date';
  }

  @override
  String get audioConsentOffNotice =>
      'Is bachay ke liye aawaz ki recording band hai. Aap yeh marhala chhor kar baqi tamam khel khel saktay hain.';

  @override
  String get audioMicDeniedNotice =>
      'Is waqt microphone ki ijazat band hai. Aap kisi bhi waqt yeh marhala chhor saktay hain.';

  @override
  String get audioMicUnavailableNotice =>
      'Is device par microphone dastiyab nahi. Aap yeh marhala chhor saktay hain.';

  @override
  String get audioRecordStart => 'Recording shuru karein';

  @override
  String get audioRecordStop => 'Recording band karein';

  @override
  String get audioRecordingInProgress =>
      'Sun rahay hain... mukammal honay par band karein dabayein.';

  @override
  String get audioPlayBack => 'Dobara sunein';

  @override
  String get audioStopPlayback => 'Playback band karein';

  @override
  String get audioRecordAgain => 'Dobara record karein';

  @override
  String get audioSaveUpload => 'Recording mehfooz karein';

  @override
  String get devAccounts => 'Development accounts';

  @override
  String get devAccountGuardian => 'Sarparast';

  @override
  String get devAccountTeacher => 'Ustaad';

  @override
  String get devAccountTherapist => 'Therapist';

  @override
  String get devAccountAdmin => 'Admin';

  @override
  String get audioConsentCheckFailed =>
      'Audio ki ijazat check nahi ho saki. Dobara koshish karein ya yeh marhala chhor dein.';

  @override
  String get audioRecordingFailed =>
      'Aawaz record nahi ho saki. Dobara koshish karein.';

  @override
  String get audioPlaybackFailed =>
      'Recording chal nahi saki. Aap isay mehfooz kar saktay hain ya dobara record kar saktay hain.';

  @override
  String get audioPreparingUpload => 'Upload ki tayari ho rahi hai…';

  @override
  String get audioUploading => 'Recording upload ho rahi hai…';

  @override
  String get audioAttaching => 'Recording attach ho rahi hai…';

  @override
  String get audioPrepareFailed =>
      'Upload ki tayari nahi ho saki. Dobara koshish karein.';

  @override
  String get audioUploadFailed =>
      'Recording upload nahi ho saki. Dobara koshish karein.';

  @override
  String get audioAttachFailed =>
      'Recording attach nahi ho saki. Dobara koshish karein.';

  @override
  String get audioCopyStorageKey => 'Storage key copy karein';

  @override
  String get audioStorageKeyCopied => 'Storage key copy ho gayi.';

  @override
  String get audioStorageKeyCopyFailed =>
      'Storage key copy nahi ho saki. Aap isay select kar ke copy kar saktay hain.';

  @override
  String get audioUploadSaved => 'Recording bahifazat mehfooz ho gayi.';

  @override
  String get audioUploadRetry => 'Dobara upload karein';

  @override
  String get audioSkipNeutral => 'Yeh marhala chhorein';

  @override
  String audioClipReady(String seconds) {
    return 'Clip tayyar hai ($seconds s · 16 kHz WAV)';
  }

  @override
  String get debugVoiceCheckTitle => 'Jumla bolne ki mashq karein';

  @override
  String get debugVoiceCheckSubtitle =>
      'Mashq ka jumla record karein aur us ka matn dekhein. Pehle haftay ki progress apni jagah rahegi.';

  @override
  String get debugVoiceCheckPrompt =>
      'Koi mukhtasar jumla bolein, dobara sunein, aur upload check karnay ke liye mehfooz karein.';

  @override
  String get debugVoiceCheckSkipped =>
      'Marhala aaram se chhor diya gaya — koi recording upload nahi hui.';

  @override
  String get speakTextInstruction =>
      'Tayyar hon to jumla buland awaaz mein parhein.';

  @override
  String get speakTextPrompt => 'Aaj sooraj chamak raha hai.';

  @override
  String get speechTranscriptPending =>
      'Recording save ho gayi. Likha hua matn tayyar ho raha hai.';

  @override
  String get speechTranscriptUnavailable =>
      'Likha hua matn dastiyab nahin. Therapist recording sun kar jaiza le sakte hain.';

  @override
  String get speechCheckTranscript => 'Likha hua matn dekhein';

  @override
  String get speechReviewsTitle => 'Bolne ka jaiza';

  @override
  String get speechReviewsEmpty =>
      'Jaizay ke liye koi recording dastiyab nahin.';

  @override
  String get speechPracticeClip => 'Mashq ki recording';

  @override
  String get speechRate => 'Recording ka jaiza dein';

  @override
  String get speechRatingWhole => 'Poora jumla sunai diya';

  @override
  String get speechRatingPart => 'Jumlay ka kuch hissa sunai diya';

  @override
  String get speechRatingUnable => 'Jaiza mumkin nahin';
}
