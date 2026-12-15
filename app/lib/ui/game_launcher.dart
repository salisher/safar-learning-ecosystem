import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../comfort_controller.dart';
import '../events/event_queue.dart';
import 'assessment_screen.dart';
import 'copy_the_pattern_screen.dart';
import 'stars_not_clouds_screen.dart';
import 'speak_this_line_screen.dart';

/// Shared launch inputs handed to every registered game screen.
class GameLaunchContext {
  const GameLaunchContext({
    required this.childId,
    required this.ageBand,
    required this.sessionId,
    required this.runId,
    required this.activity,
    required this.queue,
    required this.comfort,
    this.dayIndex,
    this.trialOrder,
    this.savedEventIds = const {},
    this.manifest,
  });

  final String childId;
  final String ageBand;
  final String sessionId;
  final String runId;
  final String activity;
  final EventQueue queue;
  final ComfortController comfort;
  final int? dayIndex;
  final List<String>? trialOrder;
  final Set<String> savedEventIds;
  final ActivityManifest? manifest;
}

typedef GameTrialOrderBuilder = List<String>? Function({
  required bool skip,
  required String phase,
  required String? assignmentId,
});

typedef GameScreenBuilder = Widget Function(GameLaunchContext launch);

/// One playable activity registered in [GameLauncher].
class GameRegistration {
  const GameRegistration({
    required this.activity,
    required this.activityVersion,
    required this.bundledContentVersion,
    required this.buildScreen,
    this.prepareTrialOrder,
  });

  final String activity;
  final String activityVersion;
  final String bundledContentVersion;
  final GameScreenBuilder buildScreen;
  final GameTrialOrderBuilder? prepareTrialOrder;
}

/// Central registry and launcher for playable Safar activities (F01).
///
/// New games plug in by adding one [GameRegistration] entry here; the launcher
/// loads pinned content, checks bundled offline fallback, hands the game the
/// existing [EventQueue] and [ComfortController], and opens its screen.
class GameLauncher {
  GameLauncher._();

  static final Map<String, GameRegistration> registry = {
    starsNotClouds: GameRegistration(
      activity: starsNotClouds,
      activityVersion: '2.0.0',
      bundledContentVersion: '2026.12.1',
      prepareTrialOrder:
          ({required skip, required phase, required assignmentId}) =>
              !skip && (phase == 'week1' || assignmentId != null)
              ? newStarsTrialOrder()
              : null,
      buildScreen: (launch) => StarsNotCloudsScreen(
        childId: launch.childId,
        sessionId: launch.sessionId,
        runId: launch.runId,
        ageBand: launch.ageBand,
        queue: launch.queue,
        trialOrder: launch.trialOrder,
        savedEventIds: launch.savedEventIds,
        manifest: launch.manifest,
      ),
    ),
    watchThePond: GameRegistration(
      activity: watchThePond,
      activityVersion: '2.0.0',
      bundledContentVersion: '2026.12.1',
      buildScreen: (launch) => AssessmentScreen(
        activity: watchThePond,
        childId: launch.childId,
        sessionId: launch.sessionId,
        runId: launch.runId,
        queue: launch.queue,
        dayIndex: launch.dayIndex,
        savedEventIds: launch.savedEventIds,
        manifest: launch.manifest,
      ),
    ),
    whichWord: GameRegistration(
      activity: whichWord,
      activityVersion: '1.0.0',
      bundledContentVersion: '2026.12.1',
      buildScreen: (launch) => AssessmentScreen(
        activity: whichWord,
        childId: launch.childId,
        sessionId: launch.sessionId,
        runId: launch.runId,
        queue: launch.queue,
        dayIndex: launch.dayIndex,
        savedEventIds: launch.savedEventIds,
        manifest: launch.manifest,
      ),
    ),
    speakThisLine: GameRegistration(
      activity: speakThisLine,
      activityVersion: '2.0.0',
      bundledContentVersion: '2026.12.1',
      buildScreen: (launch) => SpeakThisLineScreen(
        childId: launch.childId,
        sessionId: launch.sessionId,
        runId: launch.runId,
        queue: launch.queue,
      ),
    ),
    copyThePattern: GameRegistration(
      activity: copyThePattern,
      activityVersion: '1.0.0',
      bundledContentVersion: '2026.12.1',
      buildScreen: (launch) => CopyThePatternScreen(
        childId: launch.childId,
        sessionId: launch.sessionId,
        runId: launch.runId,
        queue: launch.queue,
        dayIndex: launch.dayIndex,
        savedEventIds: launch.savedEventIds,
        manifest: launch.manifest,
        comfort: launch.comfort,
      ),
    ),
  };

  static GameRegistration? registrationFor(String activity) =>
      registry[activity];

  static bool isRegistered(String activity) => registry.containsKey(activity);

  /// Built-in game content matches each game's original bundled version; newer
  /// server releases require their own saved or fetched manifest.
  static bool hasBundledContent(String activity, String? contentVersion) {
    if (contentVersion == null) return true;
    final registration = registry[activity];
    return registration != null &&
        registration.bundledContentVersion == contentVersion;
  }

  static List<String>? prepareTrialOrder(
    String activity, {
    required bool skip,
    required String phase,
    required String? assignmentId,
  }) => registry[activity]?.prepareTrialOrder?.call(
    skip: skip,
    phase: phase,
    assignmentId: assignmentId,
  );

  static Future<ActivityManifest?> loadPinnedManifest(
    ApiClient api,
    String activity, {
    String? contentVersion,
    ActivityManifest? cached,
  }) async {
    if (contentVersion == null) return null;
    if (cached != null &&
        cached.activity == activity &&
        cached.contentVersion == contentVersion) {
      return cached;
    }
    try {
      return await api.activityManifest(
        activity,
        contentVersion: contentVersion,
      );
    } on Exception {
      if (!hasBundledContent(activity, contentVersion)) rethrow;
      return null;
    }
  }

  static Future<String?> open(BuildContext context, GameLaunchContext launch) {
    final registration = registry[launch.activity];
    if (registration == null) {
      throw StateError('No registered game for activity ${launch.activity}');
    }
    return Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => registration.buildScreen(launch)),
    );
  }
}
