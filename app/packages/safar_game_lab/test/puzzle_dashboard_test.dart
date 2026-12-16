import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/garden_guardian/garden_art.dart';
import 'package:safar_game_lab/games/jungle_expedition/jungle_art.dart';
import 'package:safar_game_lab/games/penguin_picnic/penguin_art.dart';
import 'package:safar_game_lab/games/potion_panic/potion_art.dart';
import 'package:safar_game_lab/games/puzzles/puzzle_art.dart';
import 'package:safar_game_lab/main.dart';
import 'package:safar_game_lab/telemetry/game_telemetry.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder board<T extends CustomPainter>() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is T,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'dashboard offers exactly the six original games and four adventures',
    (tester) async {
      await tester.pumpWidget(const SafarGameLab());
      for (final name in [
        'Mango Harvest',
        'Memory Match',
        'Shape Sort',
        'Firefly Rescue',
        'River Rangers',
        'Little Railway Master',
        'Jungle Expedition',
        'Penguin Picnic',
        'Garden Guardian',
        'Potion Panic',
      ]) {
        expect(find.byKey(ValueKey('Play $name')), findsOneWidget);
      }
      expect(find.text('Robot Repair Mission'), findsNothing);
      expect(find.text('Space Cargo Commander'), findsNothing);
      expect(
        find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> && key.value.startsWith('Play ');
        }),
        findsNWidgets(10),
      );
    },
  );

  for (final name in [
    'Jungle Expedition',
    'Penguin Picnic',
    'Garden Guardian',
    'Potion Panic',
  ]) {
    testWidgets('$name supports mobile input, pause, resume and restart', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const SafarGameLab());
      final play = find.byKey(ValueKey('Play $name'));
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(find.text('Stage 1'), findsNothing);
      await tester.tap(find.text('Start game'));
      await tester.pump();

      switch (name) {
        case 'Jungle Expedition':
          final art = board<JungleArt>();
          final model =
              (tester.widget<CustomPaint>(art).painter! as JungleArt).model;
          final path = model.map.shortest(model.position, 0)!;
          final size = tester.getSize(art);
          final origin = tester.getTopLeft(art);
          final grid = PuzzleGrid(model.map.width, model.map.height);
          final start = origin + grid.center(path.first, size);
          await tester.dragFrom(
            start,
            origin + grid.center(path[1], size) - start,
          );
          for (var i = 0; i < 7; i++) {
            await tester.pump(const Duration(milliseconds: 40));
          }
          expect(model.position, path[1]);
        case 'Penguin Picnic':
          final art = board<PenguinArt>();
          final model =
              (tester.widget<CustomPaint>(art).painter! as PenguinArt).game;
          await tester.dragFrom(tester.getCenter(art), const Offset(86, 0));
          for (var i = 0; i < 7; i++) {
            await tester.pump(const Duration(milliseconds: 40));
          }
          expect(model.basketX, greaterThan(.65));
        case 'Garden Guardian':
          final art = board<GardenArt>();
          final model =
              (tester.widget<CustomPaint>(art).painter! as GardenArt).game;
          for (var i = 0; i < 14; i++) {
            await tester.pump(const Duration(milliseconds: 65));
          }
          final size = tester.getSize(art);
          final origin = tester.getTopLeft(art);
          final first = model.plants.first.position;
          final pointer = await tester.startGesture(
            origin + Offset(size.width * .5, size.height * .89),
          );
          await pointer.moveTo(
            origin + Offset(size.width * first.dx, size.height * first.dy),
          );
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 60));
          }
          await pointer.up();
          await tester.pump();
          expect(model.watered, 1);
        case 'Potion Panic':
          final from = tester.getCenter(find.byTooltip('Moon leaf'));
          final to = tester.getCenter(board<CauldronArt>());
          await tester.dragFrom(from, to - from);
          await tester.pump();
          expect(find.text('Moon leaf added.'), findsOneWidget);
      }

      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Taking a break?'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pump();
      await tester.tap(find.byTooltip('Restart'));
      await tester.pump();
      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Safar Game Lab'), findsOneWidget);
      final payload = await tester.runAsync(
        () async =>
            jsonDecode(await LocalGameTelemetry.instance.exportJson()) as Map,
      );
      final events = (payload!['sessions'] as List).expand(
        (entry) => entry['events'] as List,
      );
      expect(
        events.map((e) => e['type']),
        containsAll(['paused', 'resumed', 'session_ended']),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
