# Safar Game Lab

This Flutter package contains the ten practice games and their shared dashboard.
Host code can import `package:safar_game_lab/safar_game_lab.dart` and render
`GameHome` inside its existing Flutter app.

This initial import is reviewable in isolation. The host app does not yet
declare the package as a path dependency or open the dashboard. Gameplay
telemetry remains local to the package. The host launch context, comfort
settings, and versioned event queue are follow-up integration points. Keep
practice activity results separate from Week 1 assessment and scoring.

From this directory, run `flutter pub get`, `flutter analyze`, and `flutter test`.
