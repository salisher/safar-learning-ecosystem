import 'package:material_ui/material_ui.dart';

import 'games/firefly_rescue/firefly_model.dart';
import 'games/firefly_rescue/firefly_painter.dart';
import 'games/firefly_rescue/firefly_screen.dart';
import 'games/garden_guardian/garden_art.dart';
import 'games/garden_guardian/garden_engine.dart';
import 'games/garden_guardian/garden_screen.dart';
import 'games/jungle_expedition/jungle_art.dart';
import 'games/jungle_expedition/jungle_engine.dart';
import 'games/jungle_expedition/jungle_screen.dart';
import 'games/little_railway_master/railway_model.dart';
import 'games/little_railway_master/railway_painter.dart';
import 'games/little_railway_master/railway_screen.dart';
import 'games/mango_harvest/orchard_art.dart';
import 'games/mango_harvest/welcome_screen.dart';
import 'games/memory_match/memory_screen.dart';
import 'games/penguin_picnic/penguin_art.dart';
import 'games/penguin_picnic/penguin_engine.dart';
import 'games/penguin_picnic/penguin_screen.dart';
import 'games/potion_panic/potion_art.dart';
import 'games/potion_panic/potion_engine.dart';
import 'games/potion_panic/potion_screen.dart';
import 'games/puzzles/puzzle_model.dart';
import 'games/river_rangers/river_model.dart';
import 'games/river_rangers/river_painter.dart';
import 'games/river_rangers/river_screen.dart';
import 'games/shape_sort/shape_screen.dart';
import 'telemetry/telemetry_dialog.dart';

typedef _Game = ({
  String title,
  String description,
  List<String> categories,
  Color color,
  Widget art,
  Widget screen,
  String difficulty,
});

class GameHome extends StatefulWidget {
  const GameHome({super.key});

  @override
  State<GameHome> createState() => _GameHomeState();
}

class _GameHomeState extends State<GameHome> {
  static final _forest = FireflyPainter(FireflyModel());
  static final _river = RiverPainter(RiverModel());
  static final _railway = RailwayPainter(RailwayModel());
  static final _jungle = JungleArt(JungleEngine(PuzzleMode.practice), .5);
  static final _penguin = PenguinArt(
    PenguinEngine(PuzzleMode.practice),
    .5,
    preview: true,
  );
  static final _garden = GardenArt(
    GardenEngine(PuzzleMode.practice),
    .7,
    preview: true,
  );
  static final _potion = CauldronArt(PotionEngine(PuzzleMode.practice), .7);
  static const _categories = [
    'All Games',
    'Attention',
    'Memory',
    'Planning',
    'Logic',
    'Coordination',
  ];
  String _selected = _categories.first;

  void _open(Widget screen) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));
  }

  void _goHome() {
    final home = ModalRoute.of(context);
    Navigator.of(context).popUntil((route) => route == home);
  }

  _Game _game(
    String title,
    String description,
    List<String> categories,
    int color,
    Widget art,
    Widget screen, {
    String difficulty = 'Progressive',
  }) => (
    title: title,
    description: description,
    categories: categories,
    color: Color(color),
    art: art,
    screen: screen,
    difficulty: difficulty,
  );

  List<_Game> _games() => [
    _game(
      'Mango Harvest',
      'Pick ripe mangoes before time runs out!',
      ['Attention', 'Coordination'],
      0xff805019,
      const Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: OrchardBackdrop()),
          Positioned(top: 14, child: OrchardIcon(OrchardArt.mango, size: 65)),
          Positioned(
            bottom: 4,
            child: OrchardIcon(OrchardArt.basket, size: 92),
          ),
        ],
      ),
      WelcomeScreen(introduction: true, onHome: _goHome),
      difficulty: 'Starter',
    ),
    _game(
      'Memory Match',
      'Flip the cards and find the matching pairs.',
      ['Memory', 'Attention'],
      0xff67469c,
      const _IconArt(
        background: Color(0xffe9ddff),
        left: Icons.star_rounded,
        right: Icons.star_rounded,
        first: Color(0xff67469c),
        second: Color(0xff8c62c3),
      ),
      const MemoryScreen(),
    ),
    _game(
      'Shape Sort',
      'Find the right home for every bright shape.',
      ['Logic', 'Coordination'],
      0xff245f75,
      const _IconArt(
        background: Color(0xffd6f1fa),
        left: Icons.change_history_rounded,
        right: Icons.circle,
        first: Color(0xff19807d),
        second: Color(0xffce555e),
      ),
      const ShapeScreen(),
    ),
    _game(
      'Firefly Rescue',
      'Follow the lantern and light up the forest.',
      ['Attention', 'Coordination'],
      0xff414478,
      CustomPaint(painter: _forest),
      const FireflyScreen(),
    ),
    _game(
      'River Rangers',
      'Help a little turtle hop across the river.',
      ['Planning', 'Coordination'],
      0xff236771,
      CustomPaint(painter: _river),
      const RiverScreen(),
    ),
    _game(
      'Little Railway Master',
      'Switch the tracks to guide trains home.',
      ['Planning', 'Attention'],
      0xff79523d,
      CustomPaint(painter: _railway),
      const RailwayScreen(),
    ),
    _game(
      'Jungle Expedition',
      'Draw a jungle trail to hidden treasure.',
      ['Planning', 'Coordination'],
      0xff286447,
      CustomPaint(painter: _jungle),
      const JungleScreen(),
      difficulty: 'Starter to Expert',
    ),
    _game(
      'Penguin Picnic',
      'Slide a basket under falling fish in the snow.',
      ['Attention', 'Coordination'],
      0xff365a80,
      CustomPaint(painter: _penguin),
      const PenguinScreen(),
    ),
    _game(
      'Garden Guardian',
      'Water thirsty plants and watch them bloom.',
      ['Attention', 'Coordination'],
      0xff376e60,
      CustomPaint(painter: _garden),
      const GardenScreen(),
    ),
    _game(
      'Potion Panic',
      'Remember recipes and stir up a magical surprise.',
      ['Memory', 'Coordination'],
      0xff694d80,
      CustomPaint(painter: _potion),
      const PotionScreen(),
      difficulty: 'Starter to Expert',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 760;
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 36 : 18),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xffdcedcc),
                          child: OrchardIcon(OrchardArt.leaf, size: 30),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Safar Game Lab',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Game data',
                          onPressed: () => showGameTelemetry(context),
                          icon: const Icon(Icons.save_alt_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: EdgeInsets.all(wide ? 36 : 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        gradient: const LinearGradient(
                          colors: [Color(0xff174f3c), Color(0xff307653)],
                        ),
                      ),
                      child: Text(
                        'What will you play?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: wide ? 54 : 36,
                          height: 1.06,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 7,
                      runSpacing: 5,
                      children: [
                        for (final category in _categories)
                          ChoiceChip(
                            label: Text(category),
                            selected: category == _selected,
                            onSelected: (_) =>
                                setState(() => _selected = category),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, space) {
                        const gap = 16.0;
                        final columns = wide
                            ? 3
                            : space.maxWidth >= 510
                            ? 2
                            : 1;
                        final width =
                            (space.maxWidth - gap * (columns - 1)) / columns;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final game in _games())
                              if (_selected == _categories.first ||
                                  game.categories.contains(_selected))
                                SizedBox(
                                  width: width,
                                  child: _GameCard(
                                    title: game.title,
                                    description: game.description,
                                    color: game.color,
                                    art: game.art,
                                    difficulty: game.difficulty,
                                    onPlay: () => _open(game.screen),
                                  ),
                                ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.description,
    required this.color,
    required this.art,
    required this.onPlay,
    required this.difficulty,
  });

  final String title;
  final String description;
  final Color color;
  final Widget art;
  final VoidCallback onPlay;
  final String difficulty;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: const BorderSide(color: Color(0xffe5e6d9)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(height: 140, child: art),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(description, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 6),
          Text(
            difficulty,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: ValueKey('Play $title'),
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            onPressed: onPlay,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('Play', semanticsLabel: 'Play $title'),
          ),
        ],
      ),
    ),
  );
}

class _IconArt extends StatelessWidget {
  const _IconArt({
    required this.background,
    required this.left,
    required this.right,
    required this.first,
    required this.second,
  });

  final Color background;
  final IconData left;
  final IconData right;
  final Color first;
  final Color second;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: background,
    child: Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [_tile(left, first, -.19), _tile(right, second, .19)],
      ),
    ),
  );

  Widget _tile(IconData icon, Color color, double angle) => Transform.rotate(
    angle: angle,
    child: Container(
      width: 65,
      height: 76,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x25000000),
            blurRadius: 7,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, size: 35, color: Colors.white),
    ),
  );
}
