import 'package:material_ui/material_ui.dart';

import '../arcade/arcade_screen.dart';
import 'river_model.dart';
import 'river_painter.dart';

class RiverScreen extends StatelessWidget {
  const RiverScreen({super.key});

  @override
  Widget build(BuildContext context) => ArcadeScreen(
    title: 'River Rangers',
    accent: const Color(0xff236771),
    hint: 'Tap glowing platforms to hop across. Stop at islands and collect stars.',
    tutorial: const [
      Icons.water_rounded,
      Icons.touch_app_rounded,
      Icons.flag_rounded,
    ],
    create: RiverModel.new,
    painter: (model) => RiverPainter(model as RiverModel),
  );
}
