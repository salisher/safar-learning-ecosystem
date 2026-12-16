import 'package:material_ui/material_ui.dart';

class GameFrame extends StatelessWidget {
  const GameFrame({
    super.key,
    required this.title,
    required this.level,
    required this.levelCount,
    required this.instruction,
    required this.accent,
    required this.stats,
    required this.onRestart,
    required this.child,
  });

  final String title;
  final int level;
  final int levelCount;
  final String instruction;
  final Color accent;
  final List<String> stats;
  final VoidCallback onRestart;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        onPressed: () => Navigator.maybePop(context),
        tooltip: 'Home',
        icon: const Icon(Icons.home_rounded),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
      actions: [
        IconButton(
          onPressed: onRestart,
          tooltip: 'Restart',
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Level $level of $levelCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        instruction,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final stat in stats)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                stat,
                                style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class RoundComplete extends StatelessWidget {
  const RoundComplete({
    super.key,
    required this.finished,
    required this.summary,
    required this.onContinue,
  });

  final bool finished;
  final String summary;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            size: 64,
            color: Color(0xffa36313),
          ),
          const SizedBox(height: 10),
          Text(
            finished ? 'All levels complete!' : 'Level complete!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(summary, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onContinue,
            child: Text(finished ? 'Play again' : 'Next level'),
          ),
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Back to home'),
          ),
        ],
      ),
    ),
  );
}
