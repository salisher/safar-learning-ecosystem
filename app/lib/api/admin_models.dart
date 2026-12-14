enum StaffRole { teacher, therapist, admin }

enum StaffStatus { active, deactivated }

class StaffDirectoryQuery {
  const StaffDirectoryQuery({
    this.search = '',
    this.role,
    this.status,
    this.page = 1,
    this.pageSize = 20,
  }) : assert(page > 0),
       assert(pageSize > 0 && pageSize <= 100);

  final String search;
  final StaffRole? role;
  final StaffStatus? status;
  final int page;
  final int pageSize;

  Map<String, dynamic> toJson() => {
    if (search.trim().isNotEmpty) 'search': search.trim(),
    'role': ?role?.name,
    'status': ?status?.name,
    'offset': (page - 1) * pageSize,
    'limit': pageSize,
  };
}

class StaffAccount {
  const StaffAccount({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.isActive,
    required this.createdAt,
    required this.canDeactivate,
    this.deactivatedAt,
    this.deactivatedBy,
    this.deactivationReason,
  });

  final String id;
  final String? name;
  final String phone;
  final StaffRole role;
  final bool isActive;
  final DateTime createdAt;
  final bool canDeactivate;
  final DateTime? deactivatedAt;
  final String? deactivatedBy;
  final String? deactivationReason;

  factory StaffAccount.fromJson(Map<String, dynamic> json) => StaffAccount(
    id: json['id'] as String,
    name: json['name'] as String?,
    phone: json['phone'] as String,
    role: StaffRole.values.byName(json['role'] as String),
    isActive: json['is_active'] as bool,
    createdAt: DateTime.parse(json['created_at'] as String),
    canDeactivate: json['can_deactivate'] as bool,
    deactivatedAt: switch (json['deactivated_at']) {
      final String at => DateTime.parse(at),
      _ => null,
    },
    deactivatedBy: json['deactivated_by'] as String?,
    deactivationReason: json['deactivation_reason'] as String?,
  );
}

class StaffDirectoryPage {
  const StaffDirectoryPage(this.items, this.total, this.offset, this.limit);
  final List<StaffAccount> items;
  final int total;
  final int offset;
  final int limit;

  factory StaffDirectoryPage.fromJson(Map<String, dynamic> json) =>
      StaffDirectoryPage(
        (json['items'] as List)
            .cast<Map<String, dynamic>>()
            .map(StaffAccount.fromJson)
            .toList(),
        json['total'] as int,
        json['offset'] as int,
        json['limit'] as int,
      );
}

class StaffSummary {
  const StaffSummary({
    required this.total,
    required this.active,
    required this.teachers,
    required this.therapists,
    required this.deactivated,
  });
  final int total;
  final int active;
  final int teachers;
  final int therapists;
  final int deactivated;

  factory StaffSummary.fromJson(Map<String, dynamic> json) => StaffSummary(
    total: json['total'] as int,
    active: json['active'] as int,
    teachers: json['teachers'] as int,
    therapists: json['therapists'] as int,
    deactivated: json['deactivated'] as int,
  );
}

class CreateStaffRequest {
  const CreateStaffRequest({
    required this.name,
    required this.phone,
    required this.role,
  });
  final String name;
  final String phone;
  final StaffRole role;

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'phone': phone,
    'role': role.name,
  };
}

class DeactivateStaffRequest {
  const DeactivateStaffRequest(this.reason);
  final String reason;
  Map<String, dynamic> toJson() => {'reason': reason.trim()};
}

class ReviewWorkspace {
  const ReviewWorkspace(this.queues);
  final List<String> queues;
  factory ReviewWorkspace.fromJson(Map<String, dynamic> json) =>
      ReviewWorkspace([
        for (final queue in json['queues'] as List)
          (queue as Map<String, dynamic>)['key'] as String,
      ]);
}
