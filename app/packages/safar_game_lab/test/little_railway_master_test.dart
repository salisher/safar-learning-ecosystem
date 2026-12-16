import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/little_railway_master/railway_model.dart';
import 'package:safar_game_lab/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('rail switches lock at the junction and route all three levels', () {
    final rail = RailwayModel(random: Random(11))..begin();
    final first = rail.trains.single;
    rail.advance(.42);
    rail.select(first, 1 - first.destination);
    rail.select(first, first.destination);
    rail.advance(3.6);
    expect(first.locked, isTrue);
    rail.select(first, 1 - first.destination);
    expect(first.route, first.destination);

    var maximumActive = 0;
    var deliberatelyMissed = false;
    var deliberatelyWrong = false;
    while (!rail.finished) {
      if (rail.levelComplete) rail.nextLevel();
      for (var step = 0; step < 900 && !rail.levelComplete; step++) {
        final active = rail.trains.where((train) => !train.locked).toList();
        maximumActive = max(maximumActive, active.length);
        for (final train in active) {
          if (train.id == 1) {
            deliberatelyMissed = true;
          } else if (train.id == 2) {
            deliberatelyWrong = true;
            rail.select(train, 1 - train.destination);
          } else {
            rail.select(train, train.destination);
          }
        }
        rail.advance(.07);
      }
      expect(rail.levelComplete, isTrue);
    }
    expect(maximumActive, 3);
    expect(deliberatelyMissed && deliberatelyWrong, isTrue);
    expect(rail.score, 320);
    final session = rail.telemetry.toJson();
    final events = session['events'] as List<Map<String, Object?>>;
    expect(session['correct'], 16);
    expect(session['incorrect'], 1);
    expect(session['missed'], 1);
    expect(
      events.firstWhere(
        (event) => event['type'] == 'rail_switch_selected',
      )['reactionMs'],
      420,
    );
    final summaries = events
        .where((event) => event['type'] == 'rail_level_routing_summary')
        .map((e) => e['data'] as Map);
    expect(summaries.map((s) => s['junctions']), [1, 2, 3]);
    expect(summaries.first['incorrectSwitches'], 2);
    expect(summaries.first['routingAccuracy'], closeTo(1 / 3, .001));
  });

  testWidgets(
    'railway tutorial, accessible switches and restart work from dashboard',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(const SafarGameLab());
      final play = find.byKey(const ValueKey('Play Little Railway Master'));
      await tester.scrollUntilVisible(play, 280);
      await tester.tap(play);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start game'));
      await tester.pump();
      final rose = find.bySemanticsLabel('Junction 1, route to Rose');
      expect(rose, findsOneWidget);
      expect(find.bySemanticsLabel('Junction 1, route to Sky'), findsOneWidget);
      await tester.tap(rose);
      await tester.pump();
      expect(
        find.textContaining(RegExp('Track set|You can still switch')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Restart'));
      await tester.pump();
      expect(find.text('Trains 0/3'), findsOneWidget);
      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('Play Little Railway Master')),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );
}
