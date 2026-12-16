import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/mango_harvest/harvest_session.dart';
import 'package:safar_game_lab/main.dart';

void main() {
  test('Harvest tracks taps and misses and stops at 60 active seconds', () {
    final session = HarvestSession();
    final mango = session.items.firstWhere((item) => item.isMango);
    final leaf = session.items.firstWhere((item) => !item.isMango);
    session.tap(mango);
    session.tap(mango);
    session.tap(leaf);
    session.tapGround();
    expect(session.collected, 1);
    expect(session.incorrect, 2);
    expect(session.flights, hasLength(1));

    session.advance(1);
    expect(session.flights, isEmpty);
    session.pause();
    session.advance(90);
    expect(session.secondsLeft, 59);
    session.resume();
    session.advance(60);
    expect(session.phase, HarvestPhase.finished);
    expect(session.secondsLeft, 0);
    expect(session.elapsed, 60);
    expect(session.missed, greaterThan(0));
    expect(session.items, isEmpty);
    session.tapGround();
    expect(session.incorrect, 2);
  });

  testWidgets('Home through harvest, pause, results and replay', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const SafarGameLab());
    expect(find.text('Safar Game Lab'), findsOneWidget);
    final play = find.byKey(const ValueKey('Play Mango Harvest'));
    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(find.text('How to play'), findsOneWidget);
    await tester.tap(find.text('Start practice'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.bySemanticsLabel('Mango').first);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Leaf').first);
    await tester.pump();

    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 70));
    expect(find.text('Taking a break?'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Harvest complete!'), findsOneWidget);
    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
    expect(find.text('Incorrect taps'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(3));

    await tester.tap(find.text('Play again'));
    await tester.pump();
    expect(find.text('60 s'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Safar Game Lab'), findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SafarGameLab());
  });

  testWidgets('Memory Match counts attempts, scores pairs, and advances', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const SafarGameLab());
    final play = find.byKey(const ValueKey('Play Memory Match'));
    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();

    String label(int index) => 'Card ${index + 1}';
    Future<String> reveal(int index) async {
      await tester.tap(find.bySemanticsLabel('${label(index)}, face down'));
      await tester.pump();
      final card = find.bySemanticsLabel(RegExp('^${label(index)}, '));
      return tester.getSemantics(card).label.split(', ').last;
    }

    final symbols = <String, List<int>>{};
    for (var index = 0; index < 5; index++) {
      final face = (await reveal(index)).replaceFirst('matched ', '');
      symbols.putIfAbsent(face, () => []).add(index);
      if (index.isOdd) {
        await tester.pump(const Duration(milliseconds: 850));
      }
    }
    symbols.values.singleWhere((pair) => pair.length == 1).add(5);
    await tester.tap(find.bySemanticsLabel('${label(5)}, face down'));
    await tester.pump(const Duration(milliseconds: 850));
    expect(find.text('Moves 3'), findsOneWidget);

    for (final pair in symbols.entries) {
      if (find.text('Next level').evaluate().isNotEmpty) break;
      if (find
          .bySemanticsLabel('${label(pair.value.first)}, matched ${pair.key}')
          .evaluate()
          .isNotEmpty) {
        continue;
      }
      await reveal(pair.value.first);
      await tester.tap(
        find.bySemanticsLabel('${label(pair.value.last)}, face down'),
      );
      await tester.pump();
    }
    expect(find.text('Next level'), findsOneWidget);
    expect(find.textContaining('Completion time'), findsOneWidget);
    await tester.tap(find.text('Next level'));
    await tester.pumpAndSettle();
    expect(find.text('Level 2 of 3'), findsOneWidget);
    expect(find.text('Moves 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Restart'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1 of 3'), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Safar Game Lab'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Shape Sort responds to wrong and correct drags on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const SafarGameLab());
    final play = find.byKey(const ValueKey('Play Shape Sort'));
    await tester.scrollUntilVisible(play, 250);
    await tester.tap(play);
    await tester.pumpAndSettle();

    Future<void> drag(String shape, String target) async {
      final source = tester.getCenter(find.byTooltip('Select $shape'));
      final destination = tester.getCenter(find.text(target));
      final gesture = await tester.startGesture(source);
      await gesture.moveBy(const Offset(0, -24));
      await tester.pump();
      await gesture.moveTo(destination);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await drag('Circle', 'Square');
    expect(find.textContaining('Try again!'), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
    await drag('Circle', 'Circle');
    expect(find.text('Great match! Circle sorted.'), findsOneWidget);
    expect(find.text('Score 10'), findsOneWidget);

    for (final shape in ['Square', 'Triangle']) {
      await tester.tap(find.byTooltip('Select $shape'));
      await tester.tap(find.text(shape));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Next level'));
    await tester.pumpAndSettle();
    expect(find.text('Level 2 of 3'), findsOneWidget);
    expect(find.text('Sorted 0/8'), findsOneWidget);
    expect(find.text('Score 30'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Safar Game Lab'), findsOneWidget);
    semantics.dispose();
  });
}
