import 'package:flutter/material.dart';

import 'auth/auth_controller.dart';
import 'l10n/gen/app_localizations.dart';
import 'services.dart';
import 'ui/admin_dashboard.dart';
import 'ui/children_gate.dart';
import 'ui/login_screens.dart';
import 'ui/safar_theme.dart';
import 'ui/staff_dashboard.dart';

class SafarApp extends StatefulWidget {
  const SafarApp({super.key, required this.services});

  final Services services;

  @override
  State<SafarApp> createState() => _SafarAppState();
}

class _SafarAppState extends State<SafarApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  (AuthStatus, String?, String?)? _lastSession;

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return ServicesScope(
      services: services,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          services.locale,
          services.auth,
          services.comfort,
        ]),
        builder: (context, _) {
          final language = services.locale.language;
          final comfort = services.comfort.prefs;
          final status = services.auth.status;
          final user = services.auth.user;
          final session = (status, user?.id, user?.role);
          if (_lastSession != session) {
            _lastSession = session;
            // A sign-in or sign-out drops any screen pushed on top of the old root.
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _navigatorKey.currentState?.popUntil(
                (route) => route.isFirst,
              ),
            );
          }
          final rtl = language.textDirection == TextDirection.rtl;
          return MaterialApp(
            navigatorKey: _navigatorKey,
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            debugShowCheckedModeBanner: false,
            locale: language.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: comfort.calmMode
                ? (rtl ? SafarTheme.urduCalm : SafarTheme.latinCalm)
                : (rtl ? SafarTheme.urdu : SafarTheme.latin),
            // Roman Urdu shares the language code `ur`, which Flutter lays out
            // right-to-left; the chosen language sets the direction instead.
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              final currentScale = mq.textScaler.scale(16) / 16;
              final boostedScaler = comfort.largeText && currentScale < 1.35
                  ? const TextScaler.linear(1.35)
                  : mq.textScaler;
              return MediaQuery(
                data: mq.copyWith(
                  disableAnimations:
                      mq.disableAnimations || comfort.reducedMotion,
                  textScaler: boostedScaler,
                ),
                child: Directionality(
                  textDirection: language.textDirection,
                  child: child!,
                ),
              );
            },
            home: switch (status) {
              AuthStatus.unknown => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              AuthStatus.signedOut => const LoginFlow(),
              AuthStatus.signedIn => switch (user?.role) {
                'guardian' => ChildrenGate(key: ValueKey(user!.id)),
                'admin' => AdminDashboard(key: ValueKey(user!.id)),
                'teacher' || 'therapist' => StaffDashboard(
                  key: ValueKey((user!.id, user.role)),
                  role: user.role,
                ),
                _ => const UnconfirmedRoleScreen(),
              },
            },
          );
        },
      ),
    );
  }
}
