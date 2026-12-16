import 'package:material_ui/material_ui.dart';

import '../arcade/arcade_screen.dart';
import 'railway_model.dart';
import 'railway_painter.dart';

class RailwayScreen extends StatelessWidget {
  const RailwayScreen({super.key});

  @override
  Widget build(BuildContext context) => ArcadeScreen(
    title: 'Little Railway Master',
    accent: const Color(0xff79523d),
    hint: 'Tap the matching switch before each train reaches its junction.',
    tutorial: const [
      Icons.train_rounded,
      Icons.alt_route_rounded,
      Icons.flag_rounded,
    ],
    create: RailwayModel.new,
    painter: (model) => RailwayPainter(model as RailwayModel),
  );
}
