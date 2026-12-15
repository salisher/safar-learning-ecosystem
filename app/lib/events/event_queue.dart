import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'event_store.dart';
import 'queued_event.dart';

typedef SendBatch = Future<EventBatchResult> Function(
  List<Map<String, dynamic>> events,
);

/// The result of one sync pass.
class SyncOutcome {
  const SyncOutcome({
    required this.at,
    required this.ok,
    this.delivered = 0,
    this.duplicates = 0,
    this.parked = 0,
    this.error,
  });

  final DateTime at;

  /// Every pending event was sent and answered for.
  final bool ok;
  final int delivered;
  final int duplicates;
  final int parked;
  final ApiErrorKind? error;

  @override
  String toString() => ok
      ? 'ok: $delivered new, $duplicates duplicate, $parked held back'
      : 'failed (${error?.name ?? 'unknown'}): $delivered new, '
            '$duplicates duplicate, $parked held back before the failure';
}

/// Delay before retry number [failures] (1-based): exponential from [base], capped at
/// [max], scaled by [jitter] in [0.5, 1] so many tablets don't retry in lock-step.
Duration backoffDelay(
  int failures, {
  Duration base = const Duration(seconds: 2),
  Duration max = const Duration(minutes: 5),
  double jitter = 1,
}) {
  final exponent = min(failures - 1, 20);
  final raw = base.inMilliseconds * pow(2, exponent);
  final capped = min(raw.toDouble(), max.inMilliseconds.toDouble());
  return Duration(milliseconds: (capped * jitter.clamp(0.5, 1)).round());
}

/// Offline-first event queue (PROJECT.md rule #9, PRD FR-11).
///
/// - [enqueue] writes to local storage first; nothing waits on the network.
/// - [syncNow] sends pending events oldest-first in batches to `POST /events/batch`.
/// - An event leaves the device only once the server has answered for it (accepted or
///   duplicate). A re-send is always safe: the server de-duplicates by `event_id`.
/// - Events the server refuses (named in `rejected_events`) are parked on the device,
///   never deleted. A 422 for the whole batch is narrowed down by re-sending it one
///   event at a time; the malformed event is parked the same way.
/// - Network, 5xx, 429, 401 and other failures keep every event pending and retry
///   with exponential backoff.
class EventQueue extends ChangeNotifier {
  EventQueue({
    required this.store,
    required this.send,
    this.batchSize = 50,
    this.debounce = const Duration(seconds: 2),
    this.backoffBase = const Duration(seconds: 2),
    this.backoffMax = const Duration(minutes: 5),
    Random? random,
  }) : _random = random ?? Random();

  final EventStorage store;
  final SendBatch send;
  final int batchSize;
  final Duration debounce;
  final Duration backoffBase;
  final Duration backoffMax;
  final Random _random;

  int _pending = 0;
  int _parked = 0;
  int _consecutiveFailures = 0;
  SyncOutcome? _lastSync;
  Future<SyncOutcome>? _inFlight;
  Timer? _timer;
  bool _autoSync = false;
  bool _disposed = false;

  int get pendingCount => _pending;
  int get parkedCount => _parked;
  int get consecutiveFailures => _consecutiveFailures;
  SyncOutcome? get lastSync => _lastSync;
  bool get isSyncing => _inFlight != null;

  /// Starts automatic syncing: now, shortly after the first queued event, and on backoff.
  Future<void> start() async {
    _autoSync = true;
    await refreshCounts();
    _schedule(Duration.zero);
  }

  void stop() {
    _autoSync = false;
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    super.dispose();
  }

  Future<void> enqueue(QueuedEvent event) async {
    await store.add(event);
    await refreshCounts();
    // Keep the current deadline while trials are arriving continuously.
    if (_consecutiveFailures == 0 && _timer?.isActive != true) {
      _schedule(debounce);
    }
  }

  Future<void> refreshCounts() async {
    _pending = await store.count(EventStore.statusPending);
    _parked = await store.count(EventStore.statusParked);
    if (!_disposed) notifyListeners();
  }

  /// One sync pass. Concurrent calls share the pass already running.
  Future<SyncOutcome> syncNow() {
    if (_inFlight case final running?) return running;
    final sync = _syncAll().whenComplete(() {
      _inFlight = null;
      if (!_disposed) notifyListeners();
    });
    _inFlight = sync;
    notifyListeners();
    return sync;
  }

  void _schedule(Duration delay) {
    if (!_autoSync) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  Future<SyncOutcome> _syncAll() async {
    var delivered = 0;
    var duplicates = 0;
    var parked = 0;
    ApiErrorKind? error;

    while (error == null) {
      final batch = await store.pending(batchSize);
      if (batch.isEmpty) break;
      try {
        final result = await send([for (final e in batch) e.body]);
        final applied = await _apply(batch, result);
        if (applied == null) {
          error = ApiErrorKind.other;
          break;
        }
        delivered += applied.delivered;
        duplicates += applied.duplicates;
        parked += applied.parked;
        continue;
      } on ApiException catch (e) {
        if (e.kind != ApiErrorKind.validation) {
          await store.recordFailedAttempt(
            batch.map((e) => e.eventId),
            e.kind.name,
          );
          error = e.kind;
          break;
        }
        // 422: one malformed event fails the whole batch, and the response doesn't
        // say which. Send the batch one event at a time to find it.
      }
      final isolated = await _sendOneByOne(batch);
      delivered += isolated.delivered;
      duplicates += isolated.duplicates;
      parked += isolated.parked;
      error = isolated.error;
    }

    final ok = error == null;
    _consecutiveFailures = ok ? 0 : _consecutiveFailures + 1;
    final outcome = SyncOutcome(
      at: DateTime.now(),
      ok: ok,
      delivered: delivered,
      duplicates: duplicates,
      parked: parked,
      error: error,
    );
    _lastSync = outcome;
    // Counts only, never event contents: payloads are a child's data.
    debugPrint('[event_queue] sync $outcome');
    await refreshCounts();
    if (!ok) {
      _schedule(
        backoffDelay(
          _consecutiveFailures,
          base: backoffBase,
          max: backoffMax,
          jitter: 0.5 + _random.nextDouble() / 2,
        ),
      );
    } else if (_pending > 0 && _timer?.isActive != true) {
      // An enqueue can land after the pass's final read of pending events.
      _schedule(debounce);
    }
    return outcome;
  }

  /// Applies a batch response: parks exactly the events the server names in
  /// `rejected_events` and deletes the rest, which the server has stored. Returns
  /// null, and changes nothing, if the response doesn't add up for this batch, so a
  /// confused response can never cost an event.
  Future<SyncOutcome?> _apply(
    List<StoredEvent> batch,
    EventBatchResult result,
  ) async {
    final ids = {for (final e in batch) e.eventId};
    final refused = {
      for (final r in result.rejectedEvents) r.eventId.toLowerCase(): r.reason,
    };
    final consistent =
        result.total == batch.length &&
        result.rejected == refused.length &&
        refused.keys.every(ids.contains);
    if (!consistent) {
      await store.recordFailedAttempt(ids, 'inconsistent_response');
      return null;
    }
    for (final MapEntry(key: id, value: reason) in refused.entries) {
      await store.park(id, reason);
    }
    await store.removeDelivered(ids.where((id) => !refused.containsKey(id)));
    return SyncOutcome(
      at: DateTime.now(),
      ok: true,
      delivered: result.accepted,
      duplicates: result.duplicates,
      parked: refused.length,
    );
  }

  Future<SyncOutcome> _sendOneByOne(List<StoredEvent> batch) async {
    var delivered = 0;
    var duplicates = 0;
    var parked = 0;
    for (final event in batch) {
      try {
        final applied = await _apply([event], await send([event.body]));
        if (applied == null) {
          return SyncOutcome(
            at: DateTime.now(),
            ok: false,
            delivered: delivered,
            duplicates: duplicates,
            parked: parked,
            error: ApiErrorKind.other,
          );
        }
        delivered += applied.delivered;
        duplicates += applied.duplicates;
        parked += applied.parked;
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.validation) {
          await store.park(event.eventId, 'invalid');
          parked++;
          continue;
        }
        await store.recordFailedAttempt([event.eventId], e.kind.name);
        return SyncOutcome(
          at: DateTime.now(),
          ok: false,
          delivered: delivered,
          duplicates: duplicates,
          parked: parked,
          error: e.kind,
        );
      }
    }
    return SyncOutcome(
      at: DateTime.now(),
      ok: true,
      delivered: delivered,
      duplicates: duplicates,
      parked: parked,
    );
  }
}
