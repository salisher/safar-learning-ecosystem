import 'package:material_ui/material_ui.dart';

import '../arcade/arcade_screen.dart';
import 'firefly_model.dart';
import 'firefly_painter.dart';

class FireflyScreen extends StatelessWidget {
  const FireflyScreen({super.key});

  @override
  Widget build(BuildContext context) => ArcadeScreen(
    title: 'Firefly Rescue',
    accent: const Color(0xff414478),
    hint: 'Watch the lantern. Tap fireflies that glow the same colour.',
    tutorial: const [
      Icons.light_mode_rounded,
      Icons.bug_report_rounded,
      Icons.touch_app_rounded,
    ],
    create: FireflyModel.new,
    painter: (model) => FireflyPainter(model as FireflyModel),
  );
}
