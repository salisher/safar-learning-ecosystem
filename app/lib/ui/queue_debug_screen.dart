import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../events/queued_event.dart';
import '../l10n/gen/app_localizations.dart';
import '../play_start_store.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

/// Debug builds only: queue length, last sync result, and a way to queue test events
/// for a child so the sync path can be checked against a local backend.
class QueueDebugScreen extends StatefulWidget {
  const QueueDebugScreen({super.key, this.childId});

  /// Pre-fills the child the test events belong to.
  final String? childId;

  @override
  State<QueueDebugScreen> createState() => _QueueDebugScreenState();
}

class _QueueDebugScreenState extends State<QueueDebugScreen> {
  late final _childId = TextEditingController(text: widget.childId ?? '');
  bool _syncing = false;
  bool _adding = false;
  Object? _error;

  @override
  void dispose() {
    _childId.dispose();
    super.dispose();
  }

  bool get _childIdValid => Uuid.isValidUUID(fromString: _childId.text.trim());

  Future<void> _addTestEvents() async {
    final services = ServicesScope.of(context);
    final childId = _childId.text.trim();
    final starts = PlayStartStore(services.onboardingStore, 'debug.$childId');
    setState(() {
      _adding = true;
      _error = null;
    });
    Future<String> start(String endpoint, Map<String, dynamic> body) async {
      final pending = await starts.prepare(endpoint, body);
      final result = await services.api.postJson(
        endpoint,
        pending.body,
        idempotencyKey: pending.key,
      );
      return result['id'] as String;
    }

    try {
      final sessionId = await start('/sessions', {'child_id': childId});
      final runId = await start('/activity-runs', {
        'session_id': sessionId,
        'activity': 'stars_not_clouds',
        'activity_version': activityVersions['stars_not_clouds'],
      });
      const trials = [
        {'trial_type': 'go', 'responded': true, 'reaction_ms': 512},
        {'trial_type': 'nogo', 'responded': false, 'reaction_ms': null},
        {'trial_type': 'go', 'responded': true, 'reaction_ms': 478},
      ];
      for (final (index, payload) in trials.indexed) {
        await services.queue!.enqueue(
          QueuedEvent.create(
            childId: childId,
            sessionId: sessionId,
            activityRunId: runId,
            activity: 'stars_not_clouds',
            eventType: 'response',
            payload: payload,
            eventId: const Uuid().v5(runId, 'debug:response:$index'),
          ),
        );
      }
      await starts.clear('/activity-runs');
      await starts.clear('/sessions');
    } on Exception catch (error) {
      _error = error;
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      await ServicesScope.of(context).queue!.syncNow();
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final queue = ServicesScope.of(context).queue!;
    return ColorBlocksPage(
      title: l10n.debugQueueTitle,
      onBack: Navigator.of(context).pop,
      maxWidth: 600,
      body: ListenableBuilder(
        listenable: queue,
        builder: (context, _) {
          final last = queue.lastSync;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafarPanel(
                color: SafarColors.lavender,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.debugQueuePending(queue.pendingCount),
                      key: const Key('queue-pending'),
                    ),
                    Text(
                      l10n.debugQueueParked(queue.parkedCount),
                      key: const Key('queue-parked'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.debugLastSync(
                        last == null
                            ? l10n.debugNever
                            : ltrIsolate(
                                '${TimeOfDay.fromDateTime(last.at).format(context)} '
                                '$last',
                              ),
                      ),
                      key: const Key('queue-last-sync'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              BigButton(
                key: const Key('sync-now'),
                label: l10n.debugSyncNow,
                busy: _syncing,
                busyLabel: l10n.syncSending,
                onPressed: _syncNow,
              ),
              const SizedBox(height: 32),
              TextField(
                key: const Key('debug-child-id'),
                controller: _childId,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: l10n.debugChildId),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              if (_error case final error?)
                SafarNotice(apiErrorMessage(l10n, error), error: true),
              OutlinedButton(
                key: const Key('add-test-events'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                ),
                onPressed: _childIdValid && !_adding ? _addTestEvents : null,
                child: Text(l10n.debugAddTestEvents),
              ),
            ],
          );
        },
      ),
    );
  }
}
