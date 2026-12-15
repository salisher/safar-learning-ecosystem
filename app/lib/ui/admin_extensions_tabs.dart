import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

class AdminAuditTab extends StatefulWidget {
  const AdminAuditTab({super.key});

  @override
  State<AdminAuditTab> createState() => _AdminAuditTabState();
}

class _AdminAuditTabState extends State<AdminAuditTab> {
  static const _pageSize = 25;

  String? _actionType;
  final _staff = TextEditingController();
  final _child = TextEditingController();
  String? _staffId;
  String? _childId;
  @override
  void dispose() {
    _staff.dispose();
    _child.dispose();
    super.dispose();
  }

  void _apply() {
    _staffId = _staff.text.trim().isEmpty ? null : _staff.text.trim();
    _childId = _child.text.trim().isEmpty ? null : _child.text.trim();
    _load(reset: true);
  }

  DateTime? _dateFrom;
  DateTime? _dateTo;
  List<AdminAuditEvent> _events = const [];
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _load(reset: true);
    }
  }

  Future<void> _load({required bool reset}) async {
    final requestId = ++_requestId;
    final offset = reset ? 0 : _events.length;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final page = await ServicesScope.of(context).api.adminAuditEvents(
        actionType: _actionType,
        staffUserId: _staffId,
        childId: _childId,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _events = reset ? page.items : [..._events, ...page.items];
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on Object catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final l10n = AppLocalizations.of(context);
    final now = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _dateFrom : _dateTo) ?? now,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1),
      cancelText: l10n.dashboardCancel,
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (isFrom) {
        _dateFrom = selected;
        if (_dateTo != null && _dateTo!.isBefore(selected)) {
          _dateTo = selected;
        }
      } else {
        _dateTo = selected;
        if (_dateFrom != null && _dateFrom!.isAfter(selected)) {
          _dateFrom = selected;
        }
      }
    });
    await _load(reset: true);
  }

  String _actionLabel(AppLocalizations l10n, String actionType) =>
      switch (actionType) {
        'grant_created' => l10n.auditActionGrant,
        'grant_revoked' => l10n.auditActionRevoke,
        'staff_created' => l10n.auditActionStaffCreated,
        'staff_deactivated' => l10n.auditActionStaffDeactivated,
        _ => l10n.auditActionChildAccess,
      };

  ({String label, Color color}) _outcomeMeta(
    AppLocalizations l10n,
    String outcome,
  ) => switch (outcome) {
    'granted' => (label: l10n.auditOutcomeGranted, color: SafarColors.mint),
    'denied' => (label: l10n.auditOutcomeDenied, color: SafarColors.peach),
    _ => (label: l10n.auditOutcomeRecorded, color: SafarColors.sand),
  };

  void _showDetail(BuildContext context, AdminAuditEvent item) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final localTime = item.occurredAt.toLocal();
    final timeLabel =
        '${dates.formatMediumDate(localTime)} · ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(localTime))}';
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.auditDetailTitle),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _actionLabel(l10n, item.actionType),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(timeLabel),
            const SizedBox(height: 10),
            if (item.actorName != null || item.actorUserId != null)
              Text(
                l10n.auditActorLabel(
                  item.actorName ?? ltrIsolate(item.actorUserId ?? ''),
                ),
              ),
            if (item.targetName != null || item.targetUserId != null)
              Text(
                l10n.auditTargetLabel(
                  item.targetName ?? ltrIsolate(item.targetUserId ?? ''),
                ),
              ),
            if (item.childId != null)
              Text(l10n.adminChildRef(ltrIsolate(item.childId!))),
            if (item.detail != null) ...[
              const SizedBox(height: 8),
              Text(item.detail!),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: Navigator.of(dialog).pop,
            child: Text(l10n.dashboardCancel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final actionFilters = <(String?, String)>[
      (null, l10n.adminFilterAll),
      ('grant_created', l10n.auditActionGrant),
      ('grant_revoked', l10n.auditActionRevoke),
      ('staff_created', l10n.auditActionStaffCreated),
      ('staff_deactivated', l10n.auditActionStaffDeactivated),
      ('child_access', l10n.auditActionChildAccess),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('audit-staff'),
          controller: _staff,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l10n.auditStaffId),
          onSubmitted: (_) => _apply(),
        ),
        TextField(
          key: const Key('audit-child'),
          controller: _child,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l10n.debugChildId),
          onSubmitted: (_) => _apply(),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            key: const Key('audit-apply'),
            icon: const Icon(Icons.search),
            onPressed: _loading ? null : _apply,
            label: Text(l10n.auditApply),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in actionFilters)
              ChoiceChip(
                key: ValueKey('audit-filter-${key ?? 'all'}'),
                label: Text(label),
                selected: _actionType == key,
                onSelected: _loading
                    ? null
                    : (_) {
                        setState(() => _actionType = key);
                        _load(reset: true);
                      },
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('audit-date-from'),
              onPressed: _loading ? null : () => _pickDate(isFrom: true),
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(
                _dateFrom == null
                    ? l10n.auditFilterFromDate
                    : dates.formatMediumDate(_dateFrom!),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('audit-date-to'),
              onPressed: _loading ? null : () => _pickDate(isFrom: false),
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(
                _dateTo == null
                    ? l10n.auditFilterToDate
                    : dates.formatMediumDate(_dateTo!),
              ),
            ),
            if (_staffId != null ||
                _childId != null ||
                _actionType != null ||
                _dateFrom != null ||
                _dateTo != null)
              TextButton(
                key: const Key('audit-clear-filters'),
                onPressed: _loading
                    ? null
                    : () {
                        setState(() {
                          _staff.clear();
                          _child.clear();
                          _staffId = null;
                          _childId = null;
                          _actionType = null;
                          _dateFrom = null;
                          _dateTo = null;
                        });
                        _load(reset: true);
                      },
                child: Text(l10n.auditClearFilters),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_error != null) ...[
          SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: () => _load(reset: true)),
        ] else ...[
          if (_events.isEmpty)
            SafarNotice(l10n.auditNoEvents, key: const Key('audit-empty')),
          for (final item in _events) _auditCard(context, l10n, dates, item),
          if (_hasMore) ...[
            const SizedBox(height: 4),
            OutlinedButton(
              key: const Key('audit-load-more'),
              onPressed: _loadingMore ? null : () => _load(reset: false),
              child: Text(l10n.adminLoadMore),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _load(reset: true),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ],
      ],
    );
  }

  Widget _auditCard(
    BuildContext context,
    AppLocalizations l10n,
    MaterialLocalizations dates,
    AdminAuditEvent item,
  ) {
    final outcome = _outcomeMeta(l10n, item.outcome);
    final localTime = item.occurredAt.toLocal();
    return Card(
      key: ValueKey('audit-event-${item.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showDetail(context, item),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _badge(
                    context,
                    _actionLabel(l10n, item.actionType),
                    SafarColors.ivory,
                  ),
                  _badge(context, outcome.label, outcome.color),
                ],
              ),
              const SizedBox(height: 8),
              if (item.actorName != null)
                Text(
                  l10n.auditActorLabel(item.actorName!),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              if (item.targetName != null)
                Text(l10n.auditTargetLabel(item.targetName!)),
              if (item.detail != null) ...[
                const SizedBox(height: 4),
                Text(item.detail!),
              ],
              const SizedBox(height: 4),
              Text(
                '${dates.formatMediumDate(localTime)} · ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(localTime))}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminContentReviewTab extends StatefulWidget {
  const AdminContentReviewTab({super.key});

  @override
  State<AdminContentReviewTab> createState() => _AdminContentReviewTabState();
}

class _AdminContentReviewTabState extends State<AdminContentReviewTab> {
  String? _statusFilter;
  List<ContentVersionItem> _versions = const [];
  bool _loading = true;
  Object? _error;
  int _requestId = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _load();
    }
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ServicesScope.of(context).api
          .adminContentVersions(status: _statusFilter);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _versions = rows;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _newDraft() async {
    final api = ServicesScope.of(context).api;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _NewDraftDialog(
        save: (activity, version, locales) => api.createContentDraft(
          activity: activity,
          contentVersion: version,
          locales: locales,
        ),
      ),
    );
    if (mounted && created == true) {
      await _load();
    }
  }

  Future<void> _approve(ContentVersionItem item) async {
    if (item.id == null) return;
    final api = ServicesScope.of(context).api;
    final approved = await showDialog<bool>(
      context: context,
      builder: (_) => _ApproveDraftDialog(
        save: (note) => api.approveContentVersion(item.id!, note: note),
      ),
    );
    if (mounted && approved == true) {
      await _load();
    }
  }

  Future<void> _publish(ContentVersionItem item) async {
    if (item.id == null) return;
    final l10n = AppLocalizations.of(context);
    final api = ServicesScope.of(context).api;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.contentPublishTitle),
        content: Text(l10n.contentPublishConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            key: const Key('content-publish-confirm'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.contentPublishButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.publishContentVersion(item.id!);
      if (mounted) await _load();
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  ({String label, Color color}) _statusMeta(
    AppLocalizations l10n,
    String status,
  ) => switch (status) {
    'published' => (
      label: l10n.contentStatusPublished,
      color: SafarColors.mint,
    ),
    'approved' => (
      label: l10n.contentStatusApproved,
      color: SafarColors.lavender,
    ),
    _ => (label: l10n.contentStatusDraft, color: SafarColors.peach),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filters = <(String?, String)>[
      (null, l10n.adminFilterAll),
      ('draft', l10n.contentStatusDraft),
      ('approved', l10n.contentStatusApproved),
      ('published', l10n.contentStatusPublished),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BigButton(
          key: const Key('content-new-draft'),
          label: l10n.contentNewDraft,
          onPressed: _newDraft,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in filters)
              ChoiceChip(
                key: ValueKey('content-filter-${key ?? 'all'}'),
                label: Text(label),
                selected: _statusFilter == key,
                onSelected: _loading
                    ? null
                    : (_) {
                        setState(() => _statusFilter = key);
                        _load();
                      },
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          )
        else if (_error != null) ...[
          SafarNotice(apiErrorMessage(l10n, _error!), error: true),
          const SizedBox(height: 12),
          BigButton(label: l10n.tryAgain, onPressed: _load),
        ] else ...[
          if (_versions.isEmpty) SafarNotice(l10n.contentNoVersions),
          for (final item in _versions) _versionCard(context, l10n, item),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.dashboardRefresh),
          ),
        ],
      ],
    );
  }

  Widget _versionCard(
    BuildContext context,
    AppLocalizations l10n,
    ContentVersionItem item,
  ) {
    final status = _statusMeta(l10n, item.status);
    final dates = MaterialLocalizations.of(context);
    return Card(
      key: ValueKey('content-version-${item.activity}-${item.contentVersion}'),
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
                _badge(context, status.label, status.color),
                _badge(
                  context,
                  ltrIsolate(item.contentVersion),
                  SafarColors.ivory,
                ),
                if (item.source == 'builtin')
                  _badge(context, l10n.contentSourceBuiltin, SafarColors.sand),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              activityLabel(l10n, item.activity),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _checkChip(
                  context,
                  ok: item.hasApprovedLocales,
                  label: item.hasApprovedLocales
                      ? l10n.contentLocalesReady
                      : l10n.contentLocalesMissing,
                ),
                _checkChip(
                  context,
                  ok: item.hasAssets,
                  label: item.hasAssets
                      ? l10n.contentAssetsReady
                      : l10n.contentAssetsMissing,
                ),
              ],
            ),
            if (item.createdAt != null)
              Text(
                '${l10n.adminCreatedAt} · ${dates.formatMediumDate(item.createdAt!.toLocal())}',
              ),
            if (item.approvalNote != null) ...[
              const SizedBox(height: 8),
              Text(
                item.source == 'builtin'
                    ? (item.approvalNote!.contains('provisional')
                          ? l10n.adminStatusPending
                          : l10n.contentStatusApproved)
                    : item.approvalNote!,
              ),
            ],
            if (item.publishedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                '${l10n.contentStatusPublished} · ${dates.formatMediumDate(item.publishedAt!.toLocal())}'
                '${item.publishedByName == null ? '' : ' · ${item.publishedByName!}'}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (item.approvedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                '${l10n.contentStatusApproved} · ${dates.formatMediumDate(item.approvedAt!.toLocal())}'
                '${item.approvedByName == null ? '' : ' · ${item.approvedByName!}'}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: SafarColors.muted),
              ),
            ],
            if (item.id != null && item.status != 'published') ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (item.status == 'draft')
                    OutlinedButton(
                      key: ValueKey('content-approve-${item.id}'),
                      onPressed: item.hasApprovedLocales && item.hasAssets
                          ? () => _approve(item)
                          : null,
                      child: Text(l10n.contentApproveButton),
                    ),
                  if (item.status == 'approved')
                    FilledButton(
                      key: ValueKey('content-publish-${item.id}'),
                      onPressed: item.readyToPublish
                          ? () => _publish(item)
                          : null,
                      child: Text(l10n.contentPublishButton),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _checkChip(
    BuildContext context, {
    required bool ok,
    required String label,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        ok ? Icons.check_circle_outline : Icons.error_outline,
        size: 16,
        color: ok ? SafarColors.navy : SafarColors.error,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}

Widget _badge(BuildContext context, String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: SafarColors.line),
  ),
  child: Text(label, style: Theme.of(context).textTheme.labelLarge),
);

class _NewDraftDialog extends StatefulWidget {
  const _NewDraftDialog({required this.save});

  final Future<ContentVersionItem> Function(
    String activity,
    String contentVersion,
    List<String> locales,
  )
  save;

  @override
  State<_NewDraftDialog> createState() => _NewDraftDialogState();
}

class _NewDraftDialogState extends State<_NewDraftDialog> {
  static const _playable = [
    'stars_not_clouds',
    'watch_the_pond',
    'which_word',
    'copy_the_pattern',
  ];
  String _activity = 'copy_the_pattern';
  final _version = TextEditingController();
  bool _busy = false;
  bool _blank = false;
  Object? _error;

  @override
  void dispose() {
    _version.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cleaned = _version.text.trim();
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
      await widget.save(_activity, cleaned, const ['en', 'ur', 'ur-Latn']);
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
      title: Text(l10n.contentNewDraft),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: const Key('draft-activity'),
            initialValue: _activity,
            isExpanded: true,
            items: [
              for (final act in _playable)
                DropdownMenuItem(
                  value: act,
                  child: Text(activityLabel(l10n, act)),
                ),
            ],
            onChanged: _busy
                ? null
                : (v) => setState(() => _activity = v ?? _activity),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('draft-version'),
            controller: _version,
            enabled: !_busy,
            maxLength: 32,
            decoration: InputDecoration(
              hintText: l10n.contentVersionHint,
              errorText: _blank ? l10n.contentVersionRequired : null,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            SafarNotice(
              _error is ApiException &&
                      (_error as ApiException).statusCode == 409
                  ? l10n.contentVersionExists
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
          key: const Key('draft-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.contentNewDraft),
        ),
      ],
    );
  }
}

class _ApproveDraftDialog extends StatefulWidget {
  const _ApproveDraftDialog({required this.save});

  final Future<ContentVersionItem> Function(String note) save;

  @override
  State<_ApproveDraftDialog> createState() => _ApproveDraftDialogState();
}

class _ApproveDraftDialogState extends State<_ApproveDraftDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  bool _blank = false;
  Object? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cleaned = _note.text.trim();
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
      await widget.save(cleaned);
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
      title: Text(l10n.contentApproveTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('approve-note'),
            controller: _note,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: l10n.contentApproveNoteHint,
              errorText: _blank ? l10n.contentApproveNoteRequired : null,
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
          key: const Key('approve-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(l10n.contentApproveButton),
        ),
      ],
    );
  }
}
