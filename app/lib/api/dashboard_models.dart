import 'models.dart';

class CareTeamMember {
  const CareTeamMember({
    required this.id,
    required this.role,
    required this.active,
    required this.revoked,
    this.userId,
    this.name,
  });

  final String id;
  final String? userId;
  final String role;
  final String? name;
  final bool active;
  final bool revoked;

  factory CareTeamMember.fromJson(Map<String, dynamic> json) => CareTeamMember(
    id: json['id'] as String,
    userId: json['user_id'] as String?,
    role: json['role'] as String,
    name: json['staff_name'] as String?,
    active: json['access_active'] == true,
    revoked: json['revoked_at'] != null,
  );
}

class RecentActivity {
  const RecentActivity(this.activity, this.completedAt);

  final String activity;
  final DateTime completedAt;

  factory RecentActivity.fromJson(Map<String, dynamic> json) => RecentActivity(
    json['activity'] as String,
    DateTime.parse(json['completed_at'] as String),
  );
}

class PracticeScore {
  const PracticeScore(this.dimension, this.score);

  final String dimension;
  final double score;

  factory PracticeScore.fromJson(Map<String, dynamic> json) => PracticeScore(
    json['dimension'] as String,
    (json['score'] as num).toDouble(),
  );
}

class PlanVersion {
  const PlanVersion({
    required this.version,
    required this.active,
    required this.date,
    required this.modules,
    this.reason,
  });

  final int version;
  final bool active;
  final DateTime date;
  final String? reason;
  final List<PlanModuleWeight> modules;

  factory PlanVersion.fromJson(Map<String, dynamic> json) => PlanVersion(
    version: json['version'] as int,
    active: json['status'] == 'active',
    date: DateTime.parse(json['created_at'] as String),
    modules: [
      for (final entry in json['modules'] as List)
        PlanModuleWeight.fromJson(entry as Map<String, dynamic>),
    ],
    reason: json['reason'] as String?,
  );
}

class PracticeReview {
  const PracticeReview({
    required this.baseline,
    required this.recheck,
    required this.history,
    this.recheckAt,
  });

  final List<PracticeScore> baseline;
  final List<PracticeScore> recheck;
  final List<PlanVersion> history;
  final DateTime? recheckAt;

  factory PracticeReview.fromJson(Map<String, dynamic> json) => PracticeReview(
    baseline: [
      for (final entry in json['baseline'] as List)
        PracticeScore.fromJson(entry as Map<String, dynamic>),
    ],
    recheck: [
      for (final entry in json['latest_recheck'] as List)
        PracticeScore.fromJson(entry as Map<String, dynamic>),
    ],
    recheckAt: DateTime.tryParse(json['latest_recheck_at'] as String? ?? ''),
    history: [
      for (final entry in json['plan_history'] as List)
        PlanVersion.fromJson(entry as Map<String, dynamic>),
    ],
  );
}

class TeacherClassSummary {
  const TeacherClassSummary({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.eligibleCount,
    required this.unavailableCount,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final int eligibleCount;
  final int unavailableCount;

  factory TeacherClassSummary.fromJson(Map<String, dynamic> json) =>
      TeacherClassSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        eligibleCount: (json['eligible_count'] as num?)?.toInt() ?? 0,
        unavailableCount: (json['unavailable_count'] as num?)?.toInt() ?? 0,
      );
}

class TeacherClassMember {
  const TeacherClassMember({
    required this.id,
    required this.accessAvailable,
    this.unavailableReason,
    this.childId,
    this.childName,
    this.ageBand,
    this.avatar,
    this.assignments = const [],
  });

  final String id;
  final bool accessAvailable;
  final String? unavailableReason;
  final String? childId;
  final String? childName;
  final String? ageBand;
  final String? avatar;
  final List<PracticeAssignment> assignments;

  factory TeacherClassMember.fromJson(Map<String, dynamic> json) =>
      TeacherClassMember(
        id: json['id'] as String,
        accessAvailable: json['access_available'] == true,
        unavailableReason: json['unavailable_reason'] as String?,
        childId: json['child_id'] as String?,
        childName: json['child_name'] as String?,
        ageBand: json['age_band'] as String?,
        avatar: json['avatar'] as String?,
        assignments: [
          for (final entry in (json['assignments'] as List? ?? const []))
            PracticeAssignment.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class TeacherClassDetail {
  const TeacherClassDetail({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.members,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final List<TeacherClassMember> members;

  factory TeacherClassDetail.fromJson(Map<String, dynamic> json) =>
      TeacherClassDetail(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        members: [
          for (final entry in (json['members'] as List? ?? const []))
            TeacherClassMember.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class ClassAssignmentItem {
  const ClassAssignmentItem({required this.childId, required this.assignment});

  final String childId;
  final PracticeAssignment assignment;

  factory ClassAssignmentItem.fromJson(Map<String, dynamic> json) =>
      ClassAssignmentItem(
        childId: json['child_id'] as String,
        assignment: PracticeAssignment.fromJson(
          json['assignment'] as Map<String, dynamic>,
        ),
      );
}

class ClassAssignmentBatchResult {
  const ClassAssignmentBatchResult({
    required this.classId,
    required this.activity,
    required this.createdCount,
    required this.replayed,
    required this.assignments,
  });

  final String classId;
  final String activity;
  final int createdCount;
  final bool replayed;
  final List<ClassAssignmentItem> assignments;

  factory ClassAssignmentBatchResult.fromJson(Map<String, dynamic> json) =>
      ClassAssignmentBatchResult(
        classId: json['class_id'] as String,
        activity: json['activity'] as String,
        createdCount: (json['created_count'] as num).toInt(),
        replayed: json['replayed'] == true,
        assignments: [
          for (final entry in (json['assignments'] as List? ?? const []))
            ClassAssignmentItem.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class LearningHistoryItem {
  const LearningHistoryItem({
    required this.id,
    required this.activity,
    required this.category,
    required this.status,
    required this.occurredAt,
    this.dayIndex,
    this.dueDate,
    this.recheckSequence,
  });

  final String id;
  final String activity;
  final String category;
  final String status;
  final DateTime occurredAt;
  final int? dayIndex;
  final DateTime? dueDate;
  final int? recheckSequence;

  factory LearningHistoryItem.fromJson(Map<String, dynamic> json) =>
      LearningHistoryItem(
        id: json['id'] as String,
        activity: json['activity'] as String,
        category: json['category'] as String,
        status: json['status'] as String,
        occurredAt: DateTime.parse(json['occurred_at'] as String),
        dayIndex: json['day_index'] as int?,
        dueDate: DateTime.tryParse(json['due_date'] as String? ?? ''),
        recheckSequence: json['recheck_sequence'] as int?,
      );
}

class NextPracticeSummary {
  const NextPracticeSummary({
    required this.phase,
    required this.suggestedActivities,
    required this.pendingAssignments,
    required this.planModules,
    this.dayIndex,
    this.recheckSequence,
  });

  final String phase;
  final int? dayIndex;
  final int? recheckSequence;
  final List<String> suggestedActivities;
  final List<String> pendingAssignments;
  final List<String> planModules;

  factory NextPracticeSummary.fromJson(Map<String, dynamic> json) =>
      NextPracticeSummary(
        phase: json['phase'] as String,
        dayIndex: json['day_index'] as int?,
        recheckSequence: json['recheck_sequence'] as int?,
        suggestedActivities: List<String>.from(
          (json['suggested_activities'] as List?) ?? const [],
        ),
        pendingAssignments: List<String>.from(
          (json['pending_assignments'] as List?) ?? const [],
        ),
        planModules: List<String>.from(
          (json['plan_modules'] as List?) ?? const [],
        ),
      );
}

class BaselineSummary {
  const BaselineSummary({
    required this.hasBaseline,
    required this.dimensionsTracked,
    this.latestRecheckAt,
    this.steadyOrGrowingCount,
  });

  final bool hasBaseline;
  final DateTime? latestRecheckAt;
  final int dimensionsTracked;
  final int? steadyOrGrowingCount;

  factory BaselineSummary.fromJson(Map<String, dynamic> json) =>
      BaselineSummary(
        hasBaseline: json['has_baseline'] == true,
        latestRecheckAt: DateTime.tryParse(
          json['latest_recheck_at'] as String? ?? '',
        ),
        dimensionsTracked: (json['dimensions_tracked'] as num?)?.toInt() ?? 0,
        steadyOrGrowingCount: (json['steady_or_growing_count'] as num?)
            ?.toInt(),
      );
}

class LearningHistory {
  const LearningHistory({
    required this.childId,
    required this.hasMore,
    required this.week1CompletedDays,
    required this.week1TotalDays,
    required this.nextPractice,
    required this.baselineSummary,
    required this.items,
    this.sharedNotes = const [],
    this.appliedDays,
  });

  final String childId;
  final int? appliedDays;
  final bool hasMore;
  final List<int> week1CompletedDays;
  final int week1TotalDays;
  final NextPracticeSummary nextPractice;
  final BaselineSummary baselineSummary;
  final List<LearningHistoryItem> items;
  final List<SharedPracticeNote> sharedNotes;

  factory LearningHistory.fromJson(Map<String, dynamic> json) =>
      LearningHistory(
        childId: json['child_id'] as String,
        appliedDays: json['applied_days'] as int?,
        hasMore: json['has_more'] == true,
        week1CompletedDays: [
          for (final day in (json['week1_completed_days'] as List? ?? const []))
            (day as num).toInt(),
        ],
        week1TotalDays: (json['week1_total_days'] as num?)?.toInt() ?? 7,
        nextPractice: NextPracticeSummary.fromJson(
          json['next_practice'] as Map<String, dynamic>,
        ),
        baselineSummary: BaselineSummary.fromJson(
          json['baseline_summary'] as Map<String, dynamic>,
        ),
        items: [
          for (final entry in (json['items'] as List? ?? const []))
            LearningHistoryItem.fromJson(entry as Map<String, dynamic>),
        ],
        sharedNotes: [
          for (final entry in (json['shared_notes'] as List? ?? const []))
            SharedPracticeNote.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class StaffAccount {
  const StaffAccount({
    required this.id,
    required this.role,
    required this.phone,
    required this.isActive,
    required this.createdAt,
    this.name,
    this.deactivatedAt,
    this.deactivatedBy,
    this.deactivatedByName,
    this.deactivatedReason,
  });

  final String id;
  final String role;
  final String phone;
  final String? name;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? deactivatedAt;
  final String? deactivatedBy;
  final String? deactivatedByName;
  final String? deactivatedReason;

  factory StaffAccount.fromJson(Map<String, dynamic> json) => StaffAccount(
    id: json['id'] as String,
    role: json['role'] as String,
    phone: json['phone'] as String,
    name: json['name'] as String?,
    isActive: json['is_active'] == true,
    createdAt: DateTime.parse(json['created_at'] as String),
    deactivatedAt: DateTime.tryParse(json['deactivated_at'] as String? ?? ''),
    deactivatedBy: json['deactivated_by'] as String?,
    deactivatedByName: json['deactivated_by_name'] as String?,
    deactivatedReason: json['deactivated_reason'] as String?,
  );
}

class StaffDirectoryPage {
  const StaffDirectoryPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    required this.hasMore,
  });

  final List<StaffAccount> items;
  final int total;
  final int limit;
  final int offset;
  final bool hasMore;

  factory StaffDirectoryPage.fromJson(Map<String, dynamic> json) =>
      StaffDirectoryPage(
        items: [
          for (final entry in (json['items'] as List? ?? const []))
            StaffAccount.fromJson(entry as Map<String, dynamic>),
        ],
        total: (json['total'] as num?)?.toInt() ?? 0,
        limit: (json['limit'] as num?)?.toInt() ?? 20,
        offset: (json['offset'] as num?)?.toInt() ?? 0,
        hasMore: json['has_more'] == true,
      );
}

class StaffAuditEntry {
  const StaffAuditEntry({
    required this.id,
    required this.targetUserId,
    required this.action,
    required this.createdAt,
    this.actorUserId,
    this.actorName,
    this.reason,
  });

  final String id;
  final String targetUserId;
  final String? actorUserId;
  final String? actorName;
  final String action;
  final String? reason;
  final DateTime createdAt;

  factory StaffAuditEntry.fromJson(Map<String, dynamic> json) =>
      StaffAuditEntry(
        id: json['id'] as String,
        targetUserId: json['target_user_id'] as String,
        actorUserId: json['actor_user_id'] as String?,
        actorName: json['actor_name'] as String?,
        action: json['action'] as String,
        reason: json['reason'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class SafetyFlagReviewEntry {
  const SafetyFlagReviewEntry({
    required this.status,
    this.note,
    this.by,
    this.at,
  });

  final String status;
  final String? note;
  final String? by;
  final DateTime? at;

  factory SafetyFlagReviewEntry.fromJson(Map<String, dynamic> json) =>
      SafetyFlagReviewEntry(
        status: (json['status'] as String?) ?? '',
        note: json['note'] as String?,
        by: json['by'] as String?,
        at: DateTime.tryParse(json['at'] as String? ?? ''),
      );
}

class SafetyFlagItem {
  const SafetyFlagItem({
    required this.id,
    required this.childId,
    required this.rule,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.reviewerId,
    this.reviews = const [],
  });

  final String id;
  final String childId;
  final String rule;
  final String status;
  final String? reviewerId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<SafetyFlagReviewEntry> reviews;

  factory SafetyFlagItem.fromJson(Map<String, dynamic> json) {
    final evidence = json['evidence'] is Map
        ? json['evidence'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawReviews = evidence['reviews'] is List
        ? evidence['reviews'] as List
        : const [];
    return SafetyFlagItem(
      id: json['id'] as String,
      childId: json['child_id'] as String,
      rule: json['rule'] as String,
      status: json['status'] as String,
      reviewerId: json['reviewer_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      reviews: [
        for (final entry in rawReviews)
          if (entry is Map)
            SafetyFlagReviewEntry.fromJson(Map<String, dynamic>.from(entry)),
      ],
    );
  }
}

class SupportSignalItem {
  const SupportSignalItem({
    required this.id,
    required this.childId,
    required this.kind,
    required this.origin,
    required this.status,
    required this.createdAt,
    this.submittedBy,
    this.note,
    this.reviewerId,
    this.reviewedAt,
  });

  final String id;
  final String childId;
  final String kind;
  final String origin;
  final String status;
  final String? submittedBy;
  final String? note;
  final String? reviewerId;
  final DateTime? reviewedAt;
  final DateTime createdAt;

  factory SupportSignalItem.fromJson(Map<String, dynamic> json) =>
      SupportSignalItem(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        kind: json['kind'] as String,
        origin: json['origin'] as String,
        status: json['status'] as String,
        submittedBy: json['submitted_by'] as String?,
        note: json['note'] as String?,
        reviewerId: json['reviewer_id'] as String?,
        reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class AdminAuditEvent {
  const AdminAuditEvent({
    required this.id,
    required this.occurredAt,
    required this.actionType,
    required this.outcome,
    this.actorUserId,
    this.actorName,
    this.actorRole,
    this.targetUserId,
    this.targetName,
    this.targetRole,
    this.childId,
    this.detail,
  });

  final String id;
  final DateTime occurredAt;
  final String actionType;
  final String outcome;
  final String? actorUserId;
  final String? actorName;
  final String? actorRole;
  final String? targetUserId;
  final String? targetName;
  final String? targetRole;
  final String? childId;
  final String? detail;

  factory AdminAuditEvent.fromJson(Map<String, dynamic> json) =>
      AdminAuditEvent(
        id: json['id'] as String,
        occurredAt: DateTime.parse(json['occurred_at'] as String),
        actionType: json['action_type'] as String,
        outcome: json['outcome'] as String,
        actorUserId: json['actor_user_id'] as String?,
        actorName: json['actor_name'] as String?,
        actorRole: json['actor_role'] as String?,
        targetUserId: json['target_user_id'] as String?,
        targetName: json['target_name'] as String?,
        targetRole: json['target_role'] as String?,
        childId: json['child_id'] as String?,
        detail: json['detail'] as String?,
      );
}

class AdminAuditPage {
  const AdminAuditPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    required this.hasMore,
  });

  final List<AdminAuditEvent> items;
  final int total;
  final int limit;
  final int offset;
  final bool hasMore;

  factory AdminAuditPage.fromJson(Map<String, dynamic> json) => AdminAuditPage(
    items: [
      for (final entry in (json['items'] as List? ?? const []))
        AdminAuditEvent.fromJson(entry as Map<String, dynamic>),
    ],
    total: (json['total'] as num?)?.toInt() ?? 0,
    limit: (json['limit'] as num?)?.toInt() ?? 25,
    offset: (json['offset'] as num?)?.toInt() ?? 0,
    hasMore: json['has_more'] == true,
  );
}

class ContentVersionItem {
  const ContentVersionItem({
    required this.source,
    required this.activity,
    required this.activityVersion,
    required this.contentVersion,
    required this.status,
    required this.locales,
    required this.hasApprovedLocales,
    required this.hasAssets,
    required this.readyToPublish,
    this.id,
    this.createdAt,
    this.approvedBy,
    this.approvedByName,
    this.approvedAt,
    this.approvalNote,
    this.publishedBy,
    this.publishedByName,
    this.publishedAt,
  });

  final String? id;
  final String source;
  final String activity;
  final String activityVersion;
  final String contentVersion;
  final String status;
  final List<String> locales;
  final bool hasApprovedLocales;
  final bool hasAssets;
  final bool readyToPublish;
  final DateTime? createdAt;
  final String? approvedBy;
  final String? approvedByName;
  final DateTime? approvedAt;
  final String? approvalNote;
  final String? publishedBy;
  final String? publishedByName;
  final DateTime? publishedAt;

  factory ContentVersionItem.fromJson(Map<String, dynamic> json) =>
      ContentVersionItem(
        id: json['id'] as String?,
        source: json['source'] as String,
        activity: json['activity'] as String,
        activityVersion: json['activity_version'] as String,
        contentVersion: json['content_version'] as String,
        status: json['status'] as String,
        locales: List<String>.from((json['locales'] as List?) ?? const []),
        hasApprovedLocales: json['has_approved_locales'] == true,
        hasAssets: json['has_assets'] == true,
        readyToPublish: json['ready_to_publish'] == true,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
        approvedBy: json['approved_by'] as String?,
        approvedByName: json['approved_by_name'] as String?,
        approvedAt: DateTime.tryParse(json['approved_at'] as String? ?? ''),
        approvalNote: json['approval_note'] as String?,
        publishedBy: json['published_by'] as String?,
        publishedByName: json['published_by_name'] as String?,
        publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
      );
}

class AssignmentHistoryEvent {
  const AssignmentHistoryEvent({
    required this.id,
    required this.action,
    required this.createdAt,
    this.previousDueDate,
    this.newDueDate,
    this.reason,
  });

  final String id;
  final String action;
  final DateTime? previousDueDate;
  final DateTime? newDueDate;
  final String? reason;
  final DateTime createdAt;

  factory AssignmentHistoryEvent.fromJson(Map<String, dynamic> json) =>
      AssignmentHistoryEvent(
        id: json['id'] as String,
        action: json['action'] as String,
        previousDueDate: DateTime.tryParse(
          json['previous_due_date'] as String? ?? '',
        ),
        newDueDate: DateTime.tryParse(json['new_due_date'] as String? ?? ''),
        reason: json['reason'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class TeacherAssignmentItem {
  const TeacherAssignmentItem({
    required this.id,
    required this.childId,
    required this.childName,
    required this.activity,
    required this.activityVersion,
    required this.contentVersion,
    required this.status,
    required this.isPastDue,
    required this.createdAt,
    required this.canModify,
    this.classId,
    this.className,
    this.dueDate,
    this.completedAt,
    this.cancelledAt,
    this.updatedAt,
    this.unavailableReason,
    this.history = const [],
  });

  final String id;
  final String childId;
  final String childName;
  final String? classId;
  final String? className;
  final String activity;
  final String activityVersion;
  final String contentVersion;
  final DateTime? dueDate;
  final String status;
  final bool isPastDue;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool canModify;
  final String? unavailableReason;
  final List<AssignmentHistoryEvent> history;

  factory TeacherAssignmentItem.fromJson(Map<String, dynamic> json) =>
      TeacherAssignmentItem(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        childName: json['child_name'] as String,
        classId: json['class_id'] as String?,
        className: json['class_name'] as String?,
        activity: json['activity'] as String,
        activityVersion: json['activity_version'] as String,
        contentVersion: json['content_version'] as String,
        dueDate: DateTime.tryParse(json['due_date'] as String? ?? ''),
        status: json['status'] as String,
        isPastDue: json['is_past_due'] == true,
        completedAt: DateTime.tryParse(json['completed_at'] as String? ?? ''),
        cancelledAt: DateTime.tryParse(json['cancelled_at'] as String? ?? ''),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
        canModify: json['can_modify'] == true,
        unavailableReason: json['unavailable_reason'] as String?,
        history: [
          for (final entry in (json['history'] as List? ?? const []))
            AssignmentHistoryEvent.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class GameCoverageItem {
  const GameCoverageItem({
    required this.activity,
    required this.assignedCount,
    required this.completedCount,
    required this.pendingCount,
  });

  final String activity;
  final int assignedCount;
  final int completedCount;
  final int pendingCount;

  factory GameCoverageItem.fromJson(Map<String, dynamic> json) =>
      GameCoverageItem(
        activity: json['activity'] as String,
        assignedCount: (json['assigned_count'] as num?)?.toInt() ?? 0,
        completedCount: (json['completed_count'] as num?)?.toInt() ?? 0,
        pendingCount: (json['pending_count'] as num?)?.toInt() ?? 0,
      );
}

class CoverageFollowUpItem {
  const CoverageFollowUpItem({
    required this.assignmentId,
    required this.childId,
    required this.childName,
    required this.activity,
    required this.isPastDue,
    required this.createdAt,
    this.classId,
    this.className,
    this.dueDate,
  });

  final String assignmentId;
  final String childId;
  final String childName;
  final String? classId;
  final String? className;
  final String activity;
  final DateTime? dueDate;
  final bool isPastDue;
  final DateTime createdAt;

  factory CoverageFollowUpItem.fromJson(Map<String, dynamic> json) =>
      CoverageFollowUpItem(
        assignmentId: json['assignment_id'] as String,
        childId: json['child_id'] as String,
        childName: json['child_name'] as String,
        classId: json['class_id'] as String?,
        className: json['class_name'] as String?,
        activity: json['activity'] as String,
        dueDate: DateTime.tryParse(json['due_date'] as String? ?? ''),
        isPastDue: json['is_past_due'] == true,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class PracticeCoverageSummary {
  const PracticeCoverageSummary({
    required this.assignedTotal,
    required this.completedTotal,
    required this.pendingTotal,
    required this.pastDueTotal,
    required this.byGame,
    required this.followUps,
  });

  final int assignedTotal;
  final int completedTotal;
  final int pendingTotal;
  final int pastDueTotal;
  final List<GameCoverageItem> byGame;
  final List<CoverageFollowUpItem> followUps;

  factory PracticeCoverageSummary.fromJson(Map<String, dynamic> json) =>
      PracticeCoverageSummary(
        assignedTotal: (json['assigned_total'] as num?)?.toInt() ?? 0,
        completedTotal: (json['completed_total'] as num?)?.toInt() ?? 0,
        pendingTotal: (json['pending_total'] as num?)?.toInt() ?? 0,
        pastDueTotal: (json['past_due_total'] as num?)?.toInt() ?? 0,
        byGame: [
          for (final entry in (json['by_game'] as List? ?? const []))
            GameCoverageItem.fromJson(entry as Map<String, dynamic>),
        ],
        followUps: [
          for (final entry in (json['follow_ups'] as List? ?? const []))
            CoverageFollowUpItem.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class PracticeGoalEventItem {
  const PracticeGoalEventItem({
    required this.id,
    required this.action,
    required this.createdAt,
    this.actorName,
    this.note,
    this.followUpDate,
    this.suggestedActivity,
  });

  final String id;
  final String action;
  final String? actorName;
  final String? note;
  final DateTime? followUpDate;
  final String? suggestedActivity;
  final DateTime createdAt;

  factory PracticeGoalEventItem.fromJson(Map<String, dynamic> json) =>
      PracticeGoalEventItem(
        id: json['id'] as String,
        action: json['action'] as String,
        actorName: json['actor_name'] as String?,
        note: json['note'] as String?,
        followUpDate: DateTime.tryParse(
          json['follow_up_date'] as String? ?? '',
        ),
        suggestedActivity: json['suggested_activity'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class PracticeGoalItem {
  const PracticeGoalItem({
    required this.id,
    required this.childId,
    required this.title,
    required this.status,
    required this.isFollowUpDue,
    required this.createdAt,
    required this.updatedAt,
    this.suggestedActivity,
    this.followUpDate,
    this.createdByName,
    this.updatedByName,
    this.reviewedAt,
    this.history = const [],
  });

  final String id;
  final String childId;
  final String title;
  final String? suggestedActivity;
  final DateTime? followUpDate;
  final String status;
  final bool isFollowUpDue;
  final String? createdByName;
  final String? updatedByName;
  final DateTime? reviewedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PracticeGoalEventItem> history;

  factory PracticeGoalItem.fromJson(Map<String, dynamic> json) =>
      PracticeGoalItem(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        title: json['title'] as String,
        suggestedActivity: json['suggested_activity'] as String?,
        followUpDate: DateTime.tryParse(
          json['follow_up_date'] as String? ?? '',
        ),
        status: json['status'] as String,
        isFollowUpDue: json['is_follow_up_due'] == true,
        createdByName: json['created_by_name'] as String?,
        updatedByName: json['updated_by_name'] as String?,
        reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        history: [
          for (final entry in (json['history'] as List? ?? const []))
            PracticeGoalEventItem.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class PracticeNoteEventItem {
  const PracticeNoteEventItem({
    required this.id,
    required this.action,
    required this.createdAt,
    this.actorName,
  });

  final String id;
  final String action;
  final String? actorName;
  final DateTime createdAt;

  factory PracticeNoteEventItem.fromJson(Map<String, dynamic> json) =>
      PracticeNoteEventItem(
        id: json['id'] as String,
        action: json['action'] as String,
        actorName: json['actor_name'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class PracticeNoteItem {
  const PracticeNoteItem({
    required this.id,
    required this.childId,
    required this.whatHelped,
    required this.tryNext,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.activity,
    this.authorName,
    this.sharedByName,
    this.sharedAt,
    this.history = const [],
  });

  final String id;
  final String childId;
  final String? activity;
  final String whatHelped;
  final String tryNext;
  final String status;
  final String? authorName;
  final String? sharedByName;
  final DateTime? sharedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PracticeNoteEventItem> history;

  factory PracticeNoteItem.fromJson(Map<String, dynamic> json) =>
      PracticeNoteItem(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        activity: json['activity'] as String?,
        whatHelped: json['what_helped'] as String,
        tryNext: json['try_next'] as String,
        status: json['status'] as String,
        authorName: json['author_name'] as String?,
        sharedByName: json['shared_by_name'] as String?,
        sharedAt: DateTime.tryParse(json['shared_at'] as String? ?? ''),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        history: [
          for (final entry in (json['history'] as List? ?? const []))
            PracticeNoteEventItem.fromJson(entry as Map<String, dynamic>),
        ],
      );
}

class SharedPracticeNote {
  const SharedPracticeNote({
    required this.id,
    required this.childId,
    required this.whatHelped,
    required this.tryNext,
    required this.sharedAt,
    this.activity,
    this.authorName,
  });

  final String id;
  final String childId;
  final String? activity;
  final String whatHelped;
  final String tryNext;
  final String? authorName;
  final DateTime sharedAt;

  factory SharedPracticeNote.fromJson(Map<String, dynamic> json) =>
      SharedPracticeNote(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        activity: json['activity'] as String?,
        whatHelped: json['what_helped'] as String,
        tryNext: json['try_next'] as String,
        authorName: json['author_name'] as String?,
        sharedAt: DateTime.parse(json['shared_at'] as String),
      );
}

class AudioConsentStatus {
  const AudioConsentStatus({
    required this.childId,
    required this.audioConsentActive,
    required this.allowedActivities,
    required this.defaultContentType,
    required this.maxBytes,
    required this.maxDurationMs,
  });

  final String childId;
  final bool audioConsentActive;
  final List<String> allowedActivities;
  final String defaultContentType;
  final int maxBytes;
  final int maxDurationMs;

  factory AudioConsentStatus.fromJson(Map<String, dynamic> json) =>
      AudioConsentStatus(
        childId: json['child_id'] as String,
        audioConsentActive: json['audio_consent_active'] == true,
        allowedActivities: List<String>.from(
          (json['allowed_activities'] as List?) ?? const [],
        ),
        defaultContentType:
            (json['default_content_type'] as String?) ?? 'audio/wav',
        maxBytes: (json['max_bytes'] as num?)?.toInt() ?? 10 * 1024 * 1024,
        maxDurationMs: (json['max_duration_ms'] as num?)?.toInt() ?? 120000,
      );
}

class MediaUploadTicket {
  const MediaUploadTicket({
    required this.mediaObjectId,
    required this.uploadUrl,
    required this.storageKey,
    required this.status,
    required this.alreadyAttached,
    this.contentType,
  });

  final String mediaObjectId;
  final String uploadUrl;
  final String storageKey;
  final String status;
  final bool alreadyAttached;
  final String? contentType;

  factory MediaUploadTicket.fromJson(Map<String, dynamic> json) =>
      MediaUploadTicket(
        mediaObjectId: json['media_object_id'] as String,
        uploadUrl: json['upload_url'] as String,
        storageKey: json['storage_key'] as String,
        status: (json['status'] as String?) ?? 'pending',
        alreadyAttached: json['already_attached'] == true,
        contentType: json['content_type'] as String?,
      );
}

class MediaAttachment {
  const MediaAttachment({
    required this.mediaObjectId,
    required this.childId,
    required this.activityRunId,
    required this.kind,
    required this.storageKey,
    required this.status,
    this.clipKey,
    this.contentType,
    this.byteSize,
    this.durationMs,
    this.attachedAt,
  });

  final String mediaObjectId;
  final String childId;
  final String activityRunId;
  final String kind;
  final String storageKey;
  final String? clipKey;
  final String status;
  final String? contentType;
  final int? byteSize;
  final int? durationMs;
  final DateTime? attachedAt;

  factory MediaAttachment.fromJson(Map<String, dynamic> json) =>
      MediaAttachment(
        mediaObjectId: json['media_object_id'] as String,
        childId: json['child_id'] as String,
        activityRunId: json['activity_run_id'] as String,
        kind: (json['kind'] as String?) ?? 'audio',
        storageKey: json['storage_key'] as String,
        clipKey: json['clip_key'] as String?,
        status: (json['status'] as String?) ?? 'attached',
        contentType: json['content_type'] as String?,
        byteSize: (json['byte_size'] as num?)?.toInt(),
        durationMs: (json['duration_ms'] as num?)?.toInt(),
        attachedAt: DateTime.tryParse(json['attached_at'] as String? ?? ''),
      );
}
