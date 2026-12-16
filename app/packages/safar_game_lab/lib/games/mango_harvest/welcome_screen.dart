import 'package:material_ui/material_ui.dart';

import 'harvest_screen.dart';
import 'orchard_art.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.introduction = false, this.onHome});

  final bool introduction;
  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1220),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 720;
              final padding = wide ? 32.0 : 18.0;
              final art = const _OrchardPreview();
              final copy = _WelcomeCopy(
                introduction: introduction,
                onHome: onHome,
              );
              return SingleChildScrollView(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (introduction)
                          IconButton(
                            tooltip: 'Back to home',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: const Color(0xffe8efcf),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const OrchardIcon(OrchardArt.leaf, size: 30),
                          ),
                        const SizedBox(width: 9),
                        const Text(
                          'Safar Game Lab',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: wide ? 24 : 18),
                    if (wide)
                      Row(
                        children: [
                          Expanded(flex: 5, child: copy),
                          const SizedBox(width: 30),
                          Expanded(
                            flex: 6,
                            child: SizedBox(
                              height: (constraints.maxHeight - 128).clamp(
                                230.0,
                                550.0,
                              ),
                              child: art,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      SizedBox(
                        height: constraints.maxHeight < 510 ? 125 : 220,
                        child: art,
                      ),
                      const SizedBox(height: 18),
                      copy,
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _WelcomeCopy extends StatelessWidget {
  const _WelcomeCopy({required this.introduction, required this.onHome});

  final bool introduction;
  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          introduction ? 'How to play' : 'Mango Harvest',
          style: TextStyle(
            fontSize: MediaQuery.sizeOf(context).width > 930 ? 62 : 43,
            height: .99,
            letterSpacing: -1.8,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 15),
        if (introduction) ...[
          const _Instruction(OrchardArt.mango, 'Tap the ripe mangoes.'),
          const _Instruction(OrchardArt.leaf, 'Let the green leaves pass.'),
          const _Instruction(
            OrchardArt.basket,
            'Fill your basket in 60 seconds.',
          ),
        ] else
          const Text(
            'Visit a Pakistani mango orchard and fill your basket with ripe mangoes.',
            style: TextStyle(
              fontSize: 19,
              height: 1.35,
              color: Color(0xff486356),
            ),
          ),
        const SizedBox(height: 20),
        FilledButton.icon(
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(introduction ? 'Start practice' : 'Play Mango Harvest'),
          onPressed: () {
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => introduction
                    ? HarvestScreen(onHome: onHome)
                    : WelcomeScreen(introduction: true, onHome: onHome),
              ),
            );
          },
        ),
      ],
    ),
  );
}

class _Instruction extends StatelessWidget {
  const _Instruction(this.art, this.label);
  final OrchardArt art;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      OrchardIcon(art, size: 39),
      const SizedBox(width: 9),
      Expanded(child: Text(label, style: const TextStyle(fontSize: 17))),
    ],
  );
}

class _OrchardPreview extends StatelessWidget {
  const _OrchardPreview();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: const Stack(
      fit: StackFit.expand,
      children: [
        OrchardBackdrop(),
        Align(
          alignment: Alignment(0, .13),
          child: OrchardIcon(OrchardArt.mango, size: 88),
        ),
        Align(
          alignment: Alignment(.23, .30),
          child: OrchardIcon(OrchardArt.leaf, size: 40),
        ),
        Align(
          alignment: Alignment(0, .93),
          child: OrchardIcon(OrchardArt.basket, size: 110),
        ),
      ],
    ),
  );
}
