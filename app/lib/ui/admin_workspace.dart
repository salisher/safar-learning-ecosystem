import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'admin_extensions_tabs.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'dashboard_widgets.dart';
import 'safar_theme.dart';

enum _AdminSection { staff, reviews, audit, content }

enum _ReviewQueueKind { safety, support }

class AdminWorkspace extends StatefulWidget {
  const AdminWorkspace({super.key});

  @override
  State<AdminWorkspace> createState() => _AdminWorkspaceState();
}

class _AdminWorkspaceState extends State<AdminWorkspace> {
  static const _pageSize = 20;
  static const _sectionPreference = 'admin-section';
  static const _staffFilterPreference = 'admin-staff-filter';

  _AdminSection _section = _AdminSection.staff;

  // Staff directory state
  bool? _activeFilter;
  List<StaffAccount> _staff = const [];
  bool _staffHasMore = false;
  bool _staffLoading = true;
  bool _staffLoadingMore = false;
  Object? _staffError;
  int _staffRequestId = 0;
  bool _staffInitialized = false;

  // Review queue state
  _ReviewQueueKind _queueKind = _ReviewQueueKind.safety;
  String _safetyStatus = 'open';
  String _supportStatus = 'pending_review';
  List<SafetyFlagItem> _safetyFlags = const [];
  List<SupportSignalItem> _supportSignals = const [];
  bool _reviewsLoading = false;
  Object? _reviewsError;
  int _reviewsRequestId = 0;
  bool _reviewsInitialized = false;

  bool _initialized = false;
  bool _contextReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_restoreContext());
    }
  }

  Future<void> _restoreContext() async {
    final prefs = ServicesScope.of(context).dashboardPreferences;
    final [section, staffFilter] = await Future.wait([
      prefs.read(_sectionPreference),
      prefs.read(_staffFilterPreference),
    ]);
    if (!mounted) return;
    setState(() {
      _section =
          _AdminSection.values
              .where((item) => item.name == section)
              .firstOrNull ??
          _AdminSection.staff;
      _activeFilter = switch (staffFilter) {
        'true' => true,
        'false' => false,
        _ => null,
      };
      _contextReady = true;
    });
    _loadSection();
  }

  void _loadSection() {
    if (_section == _AdminSection.staff && !_staffInitialized) {
      unawaited(_loadStaff(reset: true));
    } else if (_section == _AdminSection.reviews && !_reviewsInitialized) {
      unawaited(_loadReviews());
    }
  }

  Future<void> _loadStaff({required bool reset}) async {
    _staffInitialized = true;
    final requestId = ++_staffRequestId;
    final offset = reset ? 0 : _staff.length;
    setState(() {
      if (reset) {
        _staffLoading = true;
        _staffError = null;
      } else {
        _staffLoadingMore = true;
      }
    });
    try {
      final page = await ServicesScope.of(context).api.staffUsers(
        isActive: _activeFilter,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted || requestId != _staffRequestId) return;
      setState(() {
        _staff = reset ? page.items : [..._staff, ...page.items];
        _staffHasMore = page.hasMore;
        _staffLoading = false;
        _staffLoadingMore = false;
      });
    } on Object catch (e) {
      if (!mounted || requestId != _staffRequestId) return;
      setState(() {
        _staffError = e;
        _staffLoading = false;
        _staffLoadingMore = false;
      });
    }
  }

  Future<void> _loadReviews() async {
    final requestId = ++_reviewsRequestId;
    _reviewsInitialized = true;
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });
    try {
      final api = ServicesScope.of(context).api;
      if (_queueKind == _ReviewQueueKind.safety) {
        final rows = await api.safetyFlags(status: _safetyStatus);
        if (!mounted || requestId != _reviewsRequestId) return;
        setState(() {
          _safetyFlags = rows;
          _reviewsLoading = false;
        });
      } else {
        final rows = await api.supportSignals(status: _supportStatus);
        if (!mounted || requestId != _reviewsRequestId) return;
        setState(() {
          _supportSignals = rows;
          _reviewsLoading = false;
        });
      }
    } on Object catch (e) {
      if (!mounted || requestId != _reviewsRequestId) return;
      setState(() {
        _reviewsError = e;
        _reviewsLoading = false;
      });
    }
  }

  void _selectSection(_AdminSection next) {
    if (_section == next) return;
    setState(() => _section = next);
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_sectionPreference, next.name),
    );
    _loadSection();
  }

  void _selectStaffFilter(bool? active) {
    if (_activeFilter == active) return;
    setState(() => _activeFilter = active);
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_staffFilterPreference, active?.toString()),
    );
    unawaited(_loadStaff(reset: true));
  }

  Future<void> _addStaff() async {
    final api = ServicesScope.of(context).api;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _AddStaffDialog(
        save: (name, phone, role) =>
            api.createStaffUser(name: name, phone: phone, role: role),
      ),
    );
    if (mounted && created == true) {
      await _loadStaff(reset: true);
    }
  }

  Future<void> _deactivateStaff(StaffAccount member) async {
    final api = ServicesScope.of(context).api;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeactivateStaffDialog(
        member: member,
        deactivate: (reason) =>
            api.deactivateStaffUser(member.id, reason: reason),
      ),
    );
    if (mounted && changed == true) {
      await _loadStaff(reset: true);
    }
  }

  Future<void> _showAudit(StaffAccount member) async {
    final api = ServicesScope.of(context).api;
    await showDialog<void>(
      context: context,
      builder: (_) => _StaffAuditDialog(
        member: member,
        load: () => api.staffUserAudit(member.id),
      ),
    );
  }

  Future<void> _reviewFlag(SafetyFlagItem flag, String targetStatus) async {
    final api = ServicesScope.of(context).api;
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _ReviewSafetyFlagDialog(
        targetStatus: targetStatus,
        save: (note) =>
            api.reviewSafetyFlag(flag.id, status: targetStatus, note: note),
      ),
    );
    if (mounted && updated == true) {
      await _loadReviews();
    }
  }

  Future<void> _reviewSignal(
    SupportSignalItem signal,
    String targetStatus,
  ) async {
    final l10n = AppLocalizations.of(context);
    final api = ServicesScope.of(context).api;
    final actionLabel = targetStatus == 'confirmed'
        ? l10n.adminReviewConfirmSignal
        : l10n.adminReviewMarkDismissed;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.adminReviewActionTitle),
        content: Text(l10n.adminReviewSignalPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            key: const Key('confirm-signal-review'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.reviewSupportSignal(signal.id, status: targetStatus);
      if (mounted) await _loadReviews();
    } on Object catch (e) {
      if (mounted) setState(() => _reviewsError = e);
    }
  }

  String _safetyStatusLabel(AppLocalizations l10n, String status) =>
      switch (status) {
        'open' => l10n.adminStatusOpen,
        'reviewed' => l10n.adminStatusReviewed,
        'referred' => l10n.adminStatusReferred,
        _ => l10n.adminStatusDismissed,
      };

  String _supportStatusLabel(AppLocalizations l10n, String status) =>
      switch (status) {
        'pending_review' => l10n.adminStatusPending,
        'confirmed' => l10n.adminStatusConfirmed,
        _ => l10n.adminStatusDismissed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_contextReady) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.loadingLabel),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('admin-tab-staff'),
              label: Text(l10n.adminTabStaff),
              selected: _section == _AdminSection.staff,
              onSelected: (_) => _selectSection(_AdminSection.staff),
            ),
            ChoiceChip(
              key: const Key('admin-tab-reviews'),
              label: Text(l10n.adminTabReviews),
              selected: _section == _AdminSection.reviews,
              onSelected: (_) => _selectSection(_AdminSection.reviews),
            ),
            ChoiceChip(
              key: const Key('admin-tab-audit'),
              label: Text(l10n.adminTabAudit),
              selected: _section == _AdminSection.audit,
              onSelected: (_) => _selectSection(_AdminSection.audit),
            ),
            ChoiceChip(
              key: const Key('admin-tab-content'),
              label: Text(l10n.adminTabContent),
              selected: _section == _AdminSection.content,
              onSelected: (_) => _selectSection(_AdminSection.content),
            ),
          ],
        ),
        const SizedBox(height: 16),
        switch (_section) {
          _AdminSection.staff => _buildStaffSection(context, l10n),
          _AdminSection.reviews => _buildReviewsSection(context, l10n),
          _AdminSection.audit => const AdminAuditTab(),
          _AdminSection.content => const AdminContentReviewTab(),
        },
      ],
    );
  }

  Widget _buildStaffSection(BuildContext context, AppLocalizations l10n) {
    final currentUserId = ServicesScope.of(context).auth.user?.id;
    final dates = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigButton(
          key: const Key('admin-add-staff'),
          label: l10n.adminAddStaff,
          onPressed: _addStaff,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('admin-staff-filter-all'),
              label: Text(l10n.adminFilterAll),
              selected: _activeFilter == null,
              onSelected: _staffLoading
                  ? null
                  : (_) => _selectStaffFilter(null),
            ),
            ChoiceChip(
              key: const Key('admin-staff-filter-active'),
              label: Text(l10n.adminFilterActive),
              selected: _activeFilter == true,
              onSelected: _staffLoading
                  ? null
                  : (_) => _selectStaffFilter(true),
            ),
            ChoiceChip(
              key: const Key('admin-staff-filter-inactive'),
              label: Text(l10n.adminFilterDeactivated),
              selected: _activeFilter == false,
              onSelected: _staffLoading
                  ? null
                  : (_) => _selectStaffFilter(false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_staffLoading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_staffError != null) ...[
          SafarNotice(
            _staffError is ApiException &&
                    const {
                      403,
                      404,
                    }.contains((_staffError as ApiException).statusCode)
                ? l10n.dashboardAccessChanged
                : apiErrorMessage(l10n, _staffError!),
            error: true,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: l10n.tryAgain,
            onPressed: () => _loadStaff(reset: true),
          ),
        ] else ...[
          if (_staff.isEmpty) SafarNotice(l10n.adminNoStaff),
          for (final member in _staff)
            Card(
              key: ValueKey('admin-staff-${member.id}'),
              color: member.isActive ? SafarColors.paper : SafarColors.sand,
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _pill(
                          context,
                          dashboardRole(l10n, member.role),
                          SafarColors.ivory,
                        ),
                        _pill(
                          context,
                          member.isActive
                              ? l10n.adminStatusActive
                              : l10n.adminStatusDeactivated,
                          member.isActive
                              ? SafarColors.mint
                              : SafarColors.peach,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      member.name ?? ltrIsolate(member.phone),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ltrIsolate(member.phone),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    if (!member.isActive &&
                        member.deactivatedReason != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        member.deactivatedAt == null
                            ? member.deactivatedReason!
                            : '${member.deactivatedReason!} · ${dates.formatMediumDate(member.deactivatedAt!.toLocal())}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          key: ValueKey('admin-staff-audit-${member.id}'),
                          onPressed: () => _showAudit(member),
                          child: Text(l10n.adminAuditButton),
                        ),
                        if (member.isActive && member.id != currentUserId)
                          OutlinedButton(
                            key: ValueKey(
                              'admin-staff-deactivate-${member.id}',
                            ),
                            onPressed: () => _deactivateStaff(member),
                            child: Text(l10n.adminDeactivate),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_staffHasMore) ...[
            const SizedBox(height: 4),
            OutlinedButton(
              key: const Key('admin-staff-load-more'),
              onPressed: _staffLoadingMore
                  ? null
                  : () => _loadStaff(reset: false),
              child: Text(l10n.adminLoadMore),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _loadStaff(reset: true),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ],
      ],
    );
  }

  Widget _buildReviewsSection(BuildContext context, AppLocalizations l10n) {
    final dates = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('admin-queue-safety'),
              label: Text(l10n.adminQueueSafety),
              selected: _queueKind == _ReviewQueueKind.safety,
              onSelected: _reviewsLoading
                  ? null
                  : (_) {
                      setState(() => _queueKind = _ReviewQueueKind.safety);
                      _loadReviews();
                    },
            ),
            ChoiceChip(
              key: const Key('admin-queue-support'),
              label: Text(l10n.adminQueueSupport),
              selected: _queueKind == _ReviewQueueKind.support,
              onSelected: _reviewsLoading
                  ? null
                  : (_) {
                      setState(() => _queueKind = _ReviewQueueKind.support);
                      _loadReviews();
                    },
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_queueKind == _ReviewQueueKind.safety)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final st in ['open', 'reviewed', 'referred', 'dismissed'])
                ChoiceChip(
                  key: ValueKey('safety-status-$st'),
                  label: Text(_safetyStatusLabel(l10n, st)),
                  selected: _safetyStatus == st,
                  onSelected: _reviewsLoading
                      ? null
                      : (_) {
                          setState(() => _safetyStatus = st);
                          _loadReviews();
                        },
                ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final st in ['pending_review', 'confirmed', 'dismissed'])
                ChoiceChip(
                  key: ValueKey('support-status-$st'),
                  label: Text(_supportStatusLabel(l10n, st)),
                  selected: _supportStatus == st,
                  onSelected: _reviewsLoading
                      ? null
                      : (_) {
                          setState(() => _supportStatus = st);
                          _loadReviews();
                        },
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (_reviewsLoading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_reviewsError != null) ...[
          SafarNotice(apiErrorMessage(l10n, _reviewsError!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _loadReviews),
        ] else if (_queueKind == _ReviewQueueKind.safety) ...[
          if (_safetyFlags.isEmpty) SafarNotice(l10n.adminNoReviewItems),
          for (final flag in _safetyFlags)
            Card(
              key: ValueKey('safety-flag-${flag.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _pill(
                          context,
                          _safetyStatusLabel(l10n, flag.status),
                          flag.status == 'open'
                              ? SafarColors.peach
                              : SafarColors.mint,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      flag.rule.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.adminChildRef(ltrIsolate(flag.childId)),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    Text(
                      dates.formatMediumDate(flag.createdAt.toLocal()),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    for (final entry in flag.reviews) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_safetyStatusLabel(l10n, entry.status)}'
                        '${entry.note == null ? '' : ' · ${entry.note!}'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (flag.status == 'open' || flag.status == 'reviewed') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (flag.status == 'open')
                            OutlinedButton(
                              key: ValueKey('flag-review-${flag.id}'),
                              onPressed: () => _reviewFlag(flag, 'reviewed'),
                              child: Text(l10n.adminReviewMarkReviewed),
                            ),
                          FilledButton(
                            key: ValueKey('flag-refer-${flag.id}'),
                            onPressed: () => _reviewFlag(flag, 'referred'),
                            child: Text(l10n.adminReviewMarkReferred),
                          ),
                          TextButton(
                            key: ValueKey('flag-dismiss-${flag.id}'),
                            onPressed: () => _reviewFlag(flag, 'dismissed'),
                            child: Text(l10n.adminReviewMarkDismissed),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadReviews,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ] else ...[
          if (_supportSignals.isEmpty) SafarNotice(l10n.adminNoReviewItems),
          for (final sig in _supportSignals)
            Card(
              key: ValueKey('support-signal-${sig.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _pill(
                          context,
                          _supportStatusLabel(l10n, sig.status),
                          sig.status == 'pending_review'
                              ? SafarColors.peach
                              : SafarColors.mint,
                        ),
                        _pill(
                          context,
                          sig.origin.replaceAll('_', ' '),
                          SafarColors.ivory,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sig.kind.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.adminChildRef(ltrIsolate(sig.childId)),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    if (sig.note != null && sig.note!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(sig.note!),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      dates.formatMediumDate(sig.createdAt.toLocal()),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: SafarColors.muted),
                    ),
                    if (sig.status == 'pending_review') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            key: ValueKey('signal-confirm-${sig.id}'),
                            onPressed: () => _reviewSignal(sig, 'confirmed'),
                            child: Text(l10n.adminReviewConfirmSignal),
                          ),
                          TextButton(
                            key: ValueKey('signal-dismiss-${sig.id}'),
                            onPressed: () => _reviewSignal(sig, 'dismissed'),
                            child: Text(l10n.adminReviewMarkDismissed),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadReviews,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ],
      ],
    );
  }

  Widget _pill(BuildContext context, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: SafarColors.line),
    ),
    child: Text(label, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _AddStaffDialog extends StatefulWidget {
  const _AddStaffDialog({required this.save});

  final Future<void> Function(String name, String phone, String role) save;

  @override
  State<_AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<_AddStaffDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String _role = 'teacher';
  bool _busy = false;
  bool _blankName = false;
  bool _blankPhone = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    _blankName = name.isEmpty;
    _blankPhone = phone.isEmpty;
    if (_blankName || _blankPhone) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save(name, phone, _role);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminAddStaff),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: const Key('add-staff-role'),
            initialValue: _role,
            isExpanded: true,
            items: [
              DropdownMenuItem(
                value: 'teacher',
                child: Text(l10n.dashboardTeacher),
              ),
              DropdownMenuItem(
                value: 'therapist',
                child: Text(l10n.dashboardTherapist),
              ),
              DropdownMenuItem(
                value: 'admin',
                child: Text(l10n.dashboardAdmin),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _role = value ?? 'teacher'),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('add-staff-name'),
            controller: _name,
            enabled: !_busy,
            maxLength: 200,
            decoration: InputDecoration(
              hintText: l10n.adminStaffNameHint,
              errorText: _blankName ? l10n.adminStaffNameRequired : null,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('add-staff-phone'),
            controller: _phone,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: l10n.adminStaffPhoneHint,
              errorText: _blankPhone ? l10n.adminStaffPhoneRequired : null,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            SafarNotice(
              _error is ApiException &&
                      (_error as ApiException).statusCode == 409
                  ? l10n.adminStaffPhoneExists
                  : apiErrorMessage(l10n, _error!),
              error: true,
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          key: const Key('add-staff-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.adminAddStaff),
        ),
      ],
    );
  }
}

class _DeactivateStaffDialog extends StatefulWidget {
  const _DeactivateStaffDialog({
    required this.member,
    required this.deactivate,
  });

  final StaffAccount member;
  final Future<StaffAccount> Function(String reason) deactivate;

  @override
  State<_DeactivateStaffDialog> createState() => _DeactivateStaffDialogState();
}

class _DeactivateStaffDialogState extends State<_DeactivateStaffDialog> {
  final _reason = TextEditingController();
  bool _busy = false;
  bool _blank = false;
  Object? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cleaned = _reason.text.trim();
    if (cleaned.isEmpty) {
      setState(() => _blank = true);
      return;
    }
    setState(() {
      _busy = true;
      _blank = false;
      _error = null;
    });
    try {
      await widget.deactivate(cleaned);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminDeactivateTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.adminDeactivateConfirm),
          const SizedBox(height: 16),
          TextField(
            key: const Key('deactivate-reason'),
            controller: _reason,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: l10n.adminDeactivateReasonHint,
              errorText: _blank ? l10n.adminDeactivateReasonRequired : null,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          key: const Key('deactivate-confirm'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.adminDeactivate),
        ),
      ],
    );
  }
}

class _StaffAuditDialog extends StatefulWidget {
  const _StaffAuditDialog({required this.member, required this.load});

  final StaffAccount member;
  final Future<List<StaffAuditEntry>> Function() load;

  @override
  State<_StaffAuditDialog> createState() => _StaffAuditDialogState();
}

class _StaffAuditDialogState extends State<_StaffAuditDialog> {
  late Future<List<StaffAuditEntry>> _future = widget.load();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminAuditTitle),
      scrollable: true,
      content: FutureBuilder<List<StaffAuditEntry>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            );
          }
          if (snapshot.hasError) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafarNotice(
                  apiErrorMessage(l10n, snapshot.error!),
                  error: true,
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _future = widget.load()),
                  child: Text(l10n.tryAgain),
                ),
              ],
            );
          }
          final entries = snapshot.requireData;
          if (entries.isEmpty) {
            return Text(l10n.adminAuditEmpty);
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.action == 'deactivated'
                            ? l10n.adminAuditDeactivated
                            : l10n.adminAuditCreated,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (entry.reason != null) Text(entry.reason!),
                      Text(
                        '${dates.formatMediumDate(entry.createdAt.toLocal())}'
                        '${entry.actorName == null ? '' : ' · ${entry.actorName!}'}',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: SafarColors.muted),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
      ],
    );
  }
}

class _ReviewSafetyFlagDialog extends StatefulWidget {
  const _ReviewSafetyFlagDialog({
    required this.targetStatus,
    required this.save,
  });

  final String targetStatus;
  final Future<SafetyFlagItem> Function(String? note) save;

  @override
  State<_ReviewSafetyFlagDialog> createState() =>
      _ReviewSafetyFlagDialogState();
}

class _ReviewSafetyFlagDialogState extends State<_ReviewSafetyFlagDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final cleaned = _note.text.trim();
    try {
      await widget.save(cleaned.isEmpty ? null : cleaned);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actionLabel = switch (widget.targetStatus) {
      'reviewed' => l10n.adminReviewMarkReviewed,
      'referred' => l10n.adminReviewMarkReferred,
      _ => l10n.adminReviewMarkDismissed,
    };
    return AlertDialog(
      title: Text(l10n.adminReviewActionTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('review-flag-note'),
            controller: _note,
            enabled: !_busy,
            maxLength: 4000,
            maxLines: 3,
            decoration: InputDecoration(hintText: l10n.adminReviewNoteHint),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          key: const Key('review-flag-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
