import 'dart:math';

enum HarvestPhase { playing, paused, finished }

class OrchardItem {
  const OrchardItem(this.id, this.slot, this.isMango, this.born);

  final int id;
  final int slot;
  final bool isMango;
  final double born;
}

class BasketFlight {
  const BasketFlight(this.item, this.started);

  final OrchardItem item;
  final double started;
}

class HarvestSession {
  HarvestSession({Random? random}) : _random = random ?? Random() {
    _plant(forceMango: true);
    _plant(forceLeaf: true);
    _plant(forceMango: true);
  }

  static const duration = 60;
  static const itemLifetime = 3.6;
  static const flightDuration = .48;
  static const slotCount = 12;
  final Random _random;
  final _items = <OrchardItem>[];
  final _flights = <BasketFlight>[];
  double _nextSpawn = .85;
  int _nextId = 0;

  HarvestPhase phase = HarvestPhase.playing;
  double elapsed = 0;
  int collected = 0;
  int missed = 0;
  int incorrect = 0;

  Iterable<OrchardItem> get items => _items;
  Iterable<BasketFlight> get flights => _flights;
  int get secondsLeft => (duration - elapsed).ceil();

  void pause() {
    if (phase == HarvestPhase.playing) phase = HarvestPhase.paused;
  }

  void resume() {
    if (phase == HarvestPhase.paused) phase = HarvestPhase.playing;
  }

  void advance(double seconds) {
    if (phase != HarvestPhase.playing) return;
    final end = min(duration.toDouble(), elapsed + seconds);
    while (_nextSpawn < duration && _nextSpawn <= end) {
      elapsed = _nextSpawn;
      _expireItems();
      _plant();
      _nextSpawn += .85;
    }
    elapsed = end;
    _expireItems();
    _flights.removeWhere(
      (flight) => elapsed - flight.started >= flightDuration,
    );
    if (elapsed >= duration) {
      missed += _items.where((item) => item.isMango).length;
      _items.clear();
      _flights.clear();
      phase = HarvestPhase.finished;
    }
  }

  void tap(OrchardItem item) {
    if (phase != HarvestPhase.playing || !_items.remove(item)) return;
    if (item.isMango) {
      collected++;
      _flights.add(BasketFlight(item, elapsed));
    } else {
      incorrect++;
    }
  }

  void tapGround() {
    if (phase == HarvestPhase.playing) incorrect++;
  }

  void _expireItems() {
    _items.removeWhere((item) {
      if (elapsed - item.born < itemLifetime) return false;
      if (item.isMango) missed++;
      return true;
    });
  }

  void _plant({bool forceMango = false, bool forceLeaf = false}) {
    final occupied = _items.map((item) => item.slot).toSet();
    final available = List.generate(
      slotCount,
      (index) => index,
    ).where((slot) => !occupied.contains(slot)).toList();
    final slot = available[_random.nextInt(available.length)];
    final isMango = forceMango || (!forceLeaf && _random.nextDouble() < .68);
    _items.add(OrchardItem(_nextId++, slot, isMango, elapsed));
  }
}
