import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'harvest_session.dart';
import 'orchard_art.dart';

class HarvestScreen extends StatefulWidget {
  const HarvestScreen({super.key, this.onHome});

  final VoidCallback? onHome;

  @override
  State<HarvestScreen> createState() => _HarvestScreenState();
}

class _HarvestScreenState extends State<HarvestScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  HarvestSession _session = HarvestSession();
  Duration _previous = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final delta = elapsed - _previous;
    _previous = elapsed;
    setState(
      () => _session.advance(
        delta.inMicroseconds / Duration.microsecondsPerSecond,
      ),
    );
    if (_session.phase == HarvestPhase.finished) _ticker.stop();
  }

  void _pause() {
    if (_session.phase != HarvestPhase.playing) return;
    _ticker.stop();
    setState(_session.pause);
  }

  void _resume() {
    setState(_session.resume);
    _previous = Duration.zero;
    _ticker.start();
  }

  void _restart() {
    _ticker.stop();
    setState(() => _session = HarvestSession());
    _previous = Duration.zero;
    _ticker.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overlay = _session.phase != HarvestPhase.playing;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: overlay,
              child: IgnorePointer(
                ignoring: overlay,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Home',
                            onPressed: _goHome,
                            icon: const Icon(Icons.home_rounded),
                          ),
                          const OrchardIcon(OrchardArt.mango, size: 35),
                          Text('${_session.collected}', style: _hudStyle),
                          Expanded(
                            child: Text(
                              '${_session.secondsLeft} s',
                              textAlign: TextAlign.center,
                              semanticsLabel:
                                  '${_session.secondsLeft} seconds left',
                              style: _hudStyle,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Restart',
                            onPressed: _restart,
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                          TextButton.icon(
                            onPressed: _pause,
                            icon: const Icon(Icons.pause_rounded),
                            label: const Text('Pause'),
                          ),
                        ],
                      ),
                    ),
                    LinearProgressIndicator(
                      value: _session.elapsed / HarvestSession.duration,
                      minHeight: 4,
                      backgroundColor: const Color(0xffe5ead3),
                      color: const Color(0xff588760),
                    ),
                    Expanded(
                      child: _OrchardField(
                        session: _session,
                        onTap: (item) => setState(() => _session.tap(item)),
                        onEmptyTap: () => setState(_session.tapGround),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (overlay)
              _SessionOverlay(
                session: _session,
                onContinue: _session.phase == HarvestPhase.paused
                    ? _resume
                    : _restart,
                onExit: () => Navigator.pop(context),
                onHome: _goHome,
                onRestart: _restart,
              ),
          ],
        ),
      ),
    );
  }

  void _goHome() {
    final onHome = widget.onHome;
    if (onHome != null) {
      onHome();
    } else {
      Navigator.maybePop(context);
    }
  }

  static const _hudStyle = TextStyle(fontSize: 20, fontWeight: FontWeight.w800);
}

class _OrchardField extends StatelessWidget {
  const _OrchardField({
    required this.session,
    required this.onTap,
    required this.onEmptyTap,
  });

  final HarvestSession session;
  final ValueChanged<OrchardItem> onTap;
  final VoidCallback onEmptyTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final wide = size.width >= size.height * 1.15;
      final columns = wide ? 4 : 3;
      final rows = HarvestSession.slotCount ~/ columns;
      final targetSize = math.min(
        78.0,
        math.min(size.width / columns, size.height * .76 / rows),
      );
      final basketSize = math.min(130.0, size.height * .30);
      final basket = Offset(size.width * .5, size.height - basketSize * .64);

      Offset position(OrchardItem item, double time) {
        final age = time - item.born;
        final x =
            size.width * (.08 + (item.slot % columns + .5) * .84 / columns);
        final y =
            size.height * (.035 + (item.slot ~/ columns + .5) * .73 / rows);
        return Offset(
          x,
          y + math.sin(age * 3 + item.id) * math.min(5, targetSize * .06),
        );
      }

      Widget place(Offset center, double extent, Widget child, {Key? key}) =>
          Positioned(
            key: key,
            left: center.dx - extent / 2,
            top: center.dy - extent / 2,
            width: extent,
            height: extent,
            child: child,
          );

      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const OrchardBackdrop(),
            Positioned.fill(
              child: GestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTap: onEmptyTap,
              ),
            ),
            for (final item in session.items)
              place(
                position(item, session.elapsed),
                targetSize,
                _HarvestTarget(
                  item: item,
                  age: session.elapsed - item.born,
                  onTap: () => onTap(item),
                ),
                key: ValueKey(item.id),
              ),
            for (final flight in session.flights)
              _flight(
                flight,
                position(flight.item, flight.started),
                basket,
                targetSize,
              ),
            place(
              basket,
              basketSize,
              const IgnorePointer(child: OrchardIcon(OrchardArt.basket)),
            ),
          ],
        ),
      );
    },
  );

  Widget _flight(
    BasketFlight flight,
    Offset start,
    Offset basket,
    double extent,
  ) {
    final t =
        ((session.elapsed - flight.started) / HarvestSession.flightDuration)
            .clamp(0.0, 1.0);
    final end = basket + const Offset(0, -10);
    final center = Offset.lerp(
      start,
      end,
      Curves.easeInOut.transform(t),
    )!.translate(0, -math.sin(math.pi * t) * 32);
    final size = extent * (.80 - t * .52);
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      width: size,
      height: size,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: t * .7,
          child: const OrchardIcon(OrchardArt.mango),
        ),
      ),
    );
  }
}

class _HarvestTarget extends StatelessWidget {
  const _HarvestTarget({
    required this.item,
    required this.age,
    required this.onTap,
  });
  final OrchardItem item;
  final double age;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fade = ((HarvestSession.itemLifetime - age) / .4).clamp(.15, 1.0);
    final appear = (.6 + age * 3).clamp(.6, 1.0);
    return Semantics(
      label: item.isMango ? 'Mango' : 'Leaf',
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Opacity(
            opacity: fade,
            child: Transform.scale(
              scale: appear,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0xbffffdf0),
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: OrchardIcon(
                      item.isMango ? OrchardArt.mango : OrchardArt.leaf,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionOverlay extends StatelessWidget {
  const _SessionOverlay({
    required this.session,
    required this.onContinue,
    required this.onExit,
    required this.onHome,
    required this.onRestart,
  });

  final HarvestSession session;
  final VoidCallback onContinue;
  final VoidCallback onExit;
  final VoidCallback onHome;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final paused = session.phase == HarvestPhase.paused;
    return ColoredBox(
      color: const Color(0x96203e34),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 490),
            child: Card(
              color: const Color(0xfffffcf1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const OrchardIcon(OrchardArt.basket, size: 66),
                    Text(
                      paused ? 'Taking a break?' : 'Harvest complete!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 9),
                    if (paused)
                      Text('${session.secondsLeft} seconds left in this round.')
                    else
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _Result('Collected', session.collected),
                          _Result('Missed', session.missed),
                          _Result('Incorrect taps', session.incorrect),
                        ],
                      ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: onContinue,
                      child: Text(paused ? 'Resume' : 'Play again'),
                    ),
                    if (paused)
                      TextButton(
                        onPressed: onRestart,
                        child: const Text('Restart'),
                      ),
                    TextButton(
                      onPressed: onHome,
                      child: const Text('Back to home'),
                    ),
                    TextButton(
                      onPressed: onExit,
                      child: const Text('Back to instructions'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$value',
        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
      ),
      Text(label),
    ],
  );
}
