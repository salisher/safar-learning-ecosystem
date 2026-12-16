import 'package:material_ui/material_ui.dart';

import 'game_home.dart';

void main() => runApp(const SafarGameLab());

const ink = Color(0xff213e34);
const cream = Color(0xfffffcf1);

class SafarGameLab extends StatelessWidget {
  const SafarGameLab({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Safar Game Lab',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff347657),
        primary: const Color(0xff246348),
        onSurface: ink,
        surface: cream,
      ),
      scaffoldBackgroundColor: cream,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(136, 50),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    home: const GameHome(),
  );
}
