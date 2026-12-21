// Screenshots of every onboarding screen in English and Urdu, for layout review:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/onboarding_screenshots_test.dart -d <device>
//
// The driver saves them under screenshots/onboarding/ (not committed).
// The signed-in fixture serves all requests in memory, independent of API_BASE_URL.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/onboarding/onboarding_controller.dart';
import 'package:safar/services.dart';
import 'package:safar/ui/onboarding/onboarding_flow.dart';

import '../test/support/app_harness.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('onboarding screens in en and ur', (tester) async {
    final harness = AppHarness(signedIn: true);
    final services = harness.services;
    final locale = harness.locale;
    final controller = OnboardingController(
      api: harness.api,
      store: services.onboardingStore,
      userId: userId,
      phone: userPhone,
      forSibling: false,
    );
    await controller.load();
    expect(controller.options, isNotNull);
    expect(harness.http.requests.single.headers['Authorization'], 'Bearer jwt');

    await tester.pumpWidget(
      ServicesScope(
        services: services,
        child: ListenableBuilder(
          listenable: locale,
          builder: (context, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: locale.language.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: ThemeData(colorSchemeSeed: const Color(0xFF2E7D6B)),
            builder: (context, child) => Directionality(
              textDirection: locale.language.textDirection,
              child: child!,
            ),
            home: OnboardingFlow(controller: controller, onDone: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();

    for (final language in [AppLanguage.english, AppLanguage.urdu]) {
      await locale.set(language);
      // Empty first screen, then every screen with answers filled in.
      controller.answers = controller.answers..consentTerms = false;
      controller.goTo(OnboardingStep.consent);
      controller.next(); // shows the "please agree" message
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${language.name}_00_consent_message');

      controller.update(
        (a) => a
          ..consentTerms = true
          ..consentAudio = true
          ..guardianName = 'Amina Bibi'
          ..guardianRelationship = 'mother'
          ..childName = 'Muhammad Ali'
          ..dateOfBirth = DateTime(2018, 5, 1)
          ..area = 'lahore'
          ..schooling = 'school'
          ..schoolIsNew = false
          ..grade = '3'
          ..homeLanguages = ['urdu', 'punjabi']
          ..gender = 'male'
          ..avatar = 'owl',
      );
      final steps = controller.steps;
      for (var i = 0; i < steps.length; i++) {
        controller.goTo(steps[i]);
        await tester.pumpAndSettle();
        final n = (i + 1).toString().padLeft(2, '0');
        await binding.takeScreenshot('${language.name}_${n}_${steps[i].name}');
      }
    }
    expect(harness.http.requests.single.path, '/onboarding/options');
  });
}
