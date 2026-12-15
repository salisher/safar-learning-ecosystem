import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../l10n/gen/app_localizations.dart';
import '../locale_controller.dart';
import '../services.dart';
import 'game_launcher.dart';

/// Tablet-first page body: centred, a comfortable reading width in landscape, full
/// width (with margins) in portrait or on a phone, and scrollable so the keyboard
/// never hides the button.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// A big, full-width primary button.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(72),
        textStyle: Theme.of(context).textTheme.titleLarge,
      ),
      child: !busy
          ? Text(label)
          : busyLabel == null
          ? const SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            )
          : Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                Semantics(liveRegion: true, child: Text(busyLabel!)),
              ],
            ),
    );
  }
}

/// App-bar language switch: English, Urdu (script) and Roman Urdu.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ServicesScope.of(context).locale;
    String label(AppLanguage l) => switch (l) {
      AppLanguage.english => l10n.languageEnglish,
      AppLanguage.urdu => l10n.languageUrdu,
      AppLanguage.romanUrdu => l10n.languageRomanUrdu,
    };
    return PopupMenuButton<AppLanguage>(
      key: const Key('language-switch'),
      tooltip: l10n.languageLabel,
      icon: const Icon(Icons.translate, size: 32),
      initialValue: controller.language,
      onSelected: controller.set,
      itemBuilder: (_) => [
        for (final l in AppLanguage.values)
          PopupMenuItem(
            key: Key('language-${l.name}'),
            value: l,
            child: Text(label(l), style: const TextStyle(fontSize: 22)),
          ),
      ],
    );
  }
}

String apiErrorMessage(AppLocalizations l10n, Object error) {
  if (error is ApiException) {
    return switch (error.kind) {
      ApiErrorKind.network => l10n.errorNoConnection,
      ApiErrorKind.rateLimited => l10n.loginTooManyRequests,
      _ => l10n.errorGeneric,
    };
  }
  return l10n.errorGeneric;
}

/// Wraps a phone number or code so it stays left-to-right inside an Urdu sentence.
String ltrIsolate(String text) =>
    '${String.fromCharCode(0x2066)}$text${String.fromCharCode(0x2069)}';

bool isPlayableWeek1Game(String activity) =>
    GameLauncher.isRegistered(activity);

String activityLabel(AppLocalizations l10n, String key) => switch (key) {
  'stars_not_clouds' => l10n.starsTitle,
  'sensory_setup' => l10n.activitySensory,
  'which_word' => l10n.activityWhichWord,
  'watch_the_pond' => l10n.activityPond,
  'follow_instructions' => l10n.activityFollow,
  'copy_the_pattern' => l10n.activityCopy,
  'story_and_questions' => l10n.activityStory,
  'read_and_answer' => l10n.activityRead,
  'speak_this_line' => l10n.activitySpeak,
  'name_the_picture' => l10n.activityPicture,
  'retell_the_story' => l10n.activityRetell,
  'how_does_she_feel' => l10n.activityFeel,
  'what_would_you_do' => l10n.activityWhat,
  'oops_try_again' => l10n.activityOops,
  'level_choice' => l10n.activityLevel,
  'about_me' => l10n.activityAbout,
  _ => key.replaceAll('_', ' '),
};

String moduleLabel(AppLocalizations l10n, String key) => switch (key) {
  'focus_attention' => l10n.moduleFocusAttention,
  'speech_language' => l10n.moduleSpeechLanguage,
  'social_emotional' => l10n.moduleSocialEmotional,
  'confidence_builder' => l10n.moduleConfidenceBuilder,
  'routine_sensory' => l10n.moduleRoutineSensory,
  _ => key.replaceAll('_', ' '),
};
