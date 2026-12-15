import 'dart:async';

import 'package:flutter/material.dart';

import '../api/admin_models.dart';
import '../api/dashboard_models.dart' show StaffAuditEntry;
import '../auth/phone.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'admin_widgets.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

String _displayName(AppLocalizations l10n, StaffAccount staff) =>
    staff.name ?? l10n.adminStaffMember;

String _role(AppLocalizations l10n, StaffRole role) => switch (role) {
  StaffRole.admin => l10n.dashboardAdmin,
  StaffRole.teacher => l10n.dashboardTeacher,
  StaffRole.therapist => l10n.dashboardTherapist,
};

String _status(AppLocalizations l10n, StaffStatus status) => switch (status) {
  StaffStatus.active => l10n.adminActive,
  StaffStatus.deactivated => l10n.adminInactive,
};

class StaffDirectory extends StatefulWidget {
  const StaffDirectory({super.key, this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<StaffDirectory> createState() => _StaffDirectoryState();
}

class _StaffDirectoryState extends State<StaffDirectory> {
  static const _statusPreference = 'admin-staff-filter';
  final _search = TextEditingController();
  StaffRole? _roleFilter;
  StaffStatus? _statusFilter;
  Timer? _debounce;
  int _page = 1;
  Future<StaffDirectoryPage>? _results;
  bool _loadingInitial = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadingInitial &&
        ServicesScope.of(context).auth.user?.role == 'admin') {
      _loadingInitial = true;
      unawaited(_restoreStatus());
    }
  }

  Future<void> _restoreStatus() async {
    final saved = await ServicesScope.of(context).dashboardPreferences
        .readChoice(_statusPreference, {
          for (final value in StaffStatus.values) value.name,
        });
    if (!mounted) return;
    if (_results != null) return;
    _statusFilter = saved == null ? null : StaffStatus.values.byName(saved);
    _load(page: 1);
  }

  void _saveStatus() {
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_statusPreference, _statusFilter?.name),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<StaffDirectoryPage> _fetch() =>
      ServicesScope.of(context).api.staffDirectory(
        StaffDirectoryQuery(
          search: _search.text,
          role: _roleFilter,
          status: _statusFilter,
          page: _page,
        ),
      );

  void _load({int? page}) {
    _debounce?.cancel();
    setState(() {
      _page = page ?? _page;
      final results = _fetch();
      // The request can finish before AdminLoad subscribes, including when a
      // rejected session closes the route. Keep the original result for the UI.
      unawaited(results.then<void>((_) {}, onError: (Object _) {}));
      _results = results;
    });
  }

  void _clear() {
    _search.clear();
    _roleFilter = null;
    _statusFilter = null;
    _saveStatus();
    _load(page: 1);
  }

  Future<void> _create() async {
    final created = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const CreateStaffScreen()));
    if (!mounted || created != true) return;
    _clear();
    widget.onChanged?.call();
  }

  void _changed() {
    if (!mounted) return;
    _load(page: 1);
    widget.onChanged?.call();
  }

  void _details(String id) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _StaffDetails(id: id, onChanged: _changed),
      ),
    );
  }

  Future<void> _deactivate(StaffAccount staff) async {
    if (await _confirmDeactivation(context, staff) != null) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPage(
      title: l10n.adminDirectory,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('staff-search'),
                  controller: _search,
                  maxLength: 200,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: l10n.adminSearch,
                    prefixIcon: const Icon(Icons.search),
                    counterText: '',
                  ),
                  onSubmitted: (_) => _load(page: 1),
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce = Timer(
                      const Duration(milliseconds: 300),
                      () => _load(page: 1),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AdminWrap(
                  minWidth: 230,
                  children: [
                    _Filter(
                      key: const Key('staff-role-filter'),
                      label: l10n.adminRole,
                      all: l10n.adminAllRoles,
                      choices: StaffRole.values,
                      selected: _roleFilter,
                      describe: (value) => _role(l10n, value),
                      onChanged: (value) {
                        _roleFilter = value;
                        _load(page: 1);
                      },
                    ),
                    _Filter(
                      key: const Key('staff-status-filter'),
                      label: l10n.adminStatus,
                      all: l10n.adminAllStatuses,
                      choices: StaffStatus.values,
                      selected: _statusFilter,
                      describe: (value) => _status(l10n, value),
                      onChanged: (value) {
                        _statusFilter = value;
                        _saveStatus();
                        _load(page: 1);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('directory-create'),
                      onPressed: _create,
                      icon: const Icon(Icons.person_add_alt_outlined),
                      label: Text(l10n.adminCreate),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _load(),
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.dashboardRefresh),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_results case final results?)
            AdminLoad(future: results, onRetry: _load, content: _list),
        ],
      ),
    );
  }

  Widget _list(StaffDirectoryPage page) {
    final l10n = AppLocalizations.of(context);
    final filtered =
        _search.text.trim().isNotEmpty ||
        _roleFilter != null ||
        _statusFilter != null;
    if (page.items.isEmpty && page.offset == 0) {
      return SafarPanel(
        child: Column(
          children: [
            const SafarMark(Icons.group_outlined, SafarColors.mint),
            const SizedBox(height: 12),
            Text(
              filtered ? l10n.adminNoStaff : l10n.adminDirectoryEmpty,
              textAlign: TextAlign.center,
            ),
            if (filtered)
              TextButton(
                onPressed: _clear,
                child: Text(l10n.adminClearFilters),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (page.items.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
              return constraints.maxWidth >= 800 && scale <= 1.35
                  ? _table(page.items)
                  : AdminWrap(
                      minWidth: 350,
                      children: [for (final staff in page.items) _card(staff)],
                    );
            },
          ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            OutlinedButton(
              key: const Key('staff-previous'),
              onPressed: page.offset > 0 ? () => _load(page: _page - 1) : null,
              child: Text(l10n.adminPrevious),
            ),
            if (page.items.isNotEmpty)
              Text(
                l10n.adminPageRange(
                  page.offset + 1,
                  page.offset + page.items.length,
                  page.total,
                ),
              ),
            OutlinedButton(
              key: const Key('staff-next'),
              onPressed: page.offset + page.limit < page.total
                  ? () => _load(page: _page + 1)
                  : null,
              child: Text(l10n.adminNext),
            ),
          ],
        ),
      ],
    );
  }

  Widget _table(List<StaffAccount> accounts) {
    final l10n = AppLocalizations.of(context);
    Widget cell(Widget child) =>
        Padding(padding: const EdgeInsets.all(8), child: child);
    return SafarPanel(
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: const {
          0: FlexColumnWidth(2),
          1: FlexColumnWidth(1.2),
          2: FlexColumnWidth(1.7),
          3: FlexColumnWidth(1.5),
          4: FlexColumnWidth(2),
        },
        border: TableBorder(
          horizontalInside: BorderSide(color: Theme.of(context).dividerColor),
        ),
        children: [
          TableRow(
            children: [
              for (final heading in [
                l10n.adminStaffMember,
                l10n.adminRole,
                l10n.loginPhoneLabel,
                l10n.adminStatus,
                l10n.adminActions,
              ])
                cell(
                  Semantics(
                    header: true,
                    child: Text(
                      heading,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
            ],
          ),
          for (final staff in accounts)
            TableRow(
              children: [
                cell(Text(_displayName(l10n, staff))),
                cell(Text(_role(l10n, staff.role))),
                cell(
                  Text(
                    staff.phone,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                  ),
                ),
                cell(_StatusChip(staff)),
                cell(_actions(staff)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _card(StaffAccount staff) {
    final l10n = AppLocalizations.of(context);
    return SafarPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _displayName(l10n, staff),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(_role(l10n, staff.role)),
          Text(staff.phone, textDirection: TextDirection.ltr),
          _StatusChip(staff),
          _actions(staff),
        ],
      ),
    );
  }

  Widget _actions(StaffAccount staff) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      children: [
        TextButton(
          key: Key('staff-details-${staff.id}'),
          onPressed: () => _details(staff.id),
          child: Text(l10n.adminDetails),
        ),
        if (staff.canDeactivate)
          TextButton(
            key: Key('staff-deactivate-${staff.id}'),
            onPressed: () => _deactivate(staff),
            child: Text(l10n.adminDeactivate),
          ),
      ],
    );
  }
}

class _Filter<T extends Enum> extends StatelessWidget {
  const _Filter({
    super.key,
    required this.label,
    required this.all,
    required this.choices,
    required this.selected,
    required this.describe,
    required this.onChanged,
  });

  final String label;
  final String all;
  final List<T> choices;
  final T? selected;
  final String Function(T) describe;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        isExpanded: true,
        itemHeight: null,
        value: selected?.name ?? '',
        items: [
          DropdownMenuItem(value: '', child: Text(all)),
          for (final choice in choices)
            DropdownMenuItem(value: choice.name, child: Text(describe(choice))),
        ],
        onChanged: (name) => onChanged(
          name == null || name.isEmpty ? null : choices.byName(name),
        ),
      ),
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.staff);

  final StaffAccount staff;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ExcludeSemantics(
              child: Icon(
                staff.isActive ? Icons.check_circle_outline : Icons.block,
                size: 18,
              ),
            ),
            Text(staff.isActive ? l10n.adminActive : l10n.adminInactive),
          ],
        ),
      ),
    );
  }
}

class _StaffDetails extends StatefulWidget {
  const _StaffDetails({required this.id, required this.onChanged});

  final String id;
  final VoidCallback onChanged;

  @override
  State<_StaffDetails> createState() => _StaffDetailsState();
}

class _StaffDetailsState extends State<_StaffDetails> {
  Future<StaffAccount>? _account;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = ServicesScope.of(context);
    if (services.auth.user?.role == 'admin') {
      _account ??= services.api.staffDetails(widget.id);
    }
  }

  void _load() {
    setState(() {
      _account = ServicesScope.of(context).api.staffDetails(widget.id);
    });
  }

  Future<void> _deactivate(StaffAccount staff) async {
    final updated = await _confirmDeactivation(context, staff);
    if (updated == null || !mounted) return;
    setState(() {
      _account = Future.value(updated);
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final account = _account;
    final dates = MaterialLocalizations.of(context);
    final clock = MediaQuery.alwaysUse24HourFormatOf(context);
    String dateTime(DateTime value) {
      final date = value.toLocal();
      return '${dates.formatMediumDate(date)} · ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: clock)}';
    }

    return AdminPage(
      title: l10n.adminDetails,
      maxWidth: 640,
      body: account == null
          ? const SizedBox.shrink()
          : AdminLoad(
              future: account,
              onRetry: _load,
              content: (staff) => SafarPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayName(l10n, staff),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    _StatusChip(staff),
                    for (final (label, value) in [
                      (l10n.adminRole, _role(l10n, staff.role)),
                      (l10n.loginPhoneLabel, ltrIsolate(staff.phone)),
                      (l10n.adminCreatedAt, dateTime(staff.createdAt)),
                      if (staff.deactivatedAt case final date?)
                        (l10n.adminDeactivatedAt, dateTime(date)),
                      if (staff.deactivatedBy case final id?)
                        (l10n.adminDeactivatedBy, ltrIsolate(id)),
                      if (staff.deactivationReason case final reason?)
                        (l10n.adminDeactivateReason, reason),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            Text(value),
                          ],
                        ),
                      ),
                    OutlinedButton.icon(
                      key: Key('staff-audit-${staff.id}'),
                      icon: const Icon(Icons.history),
                      label: Text(l10n.adminAuditButton),
                      onPressed: () {
                        final api = ServicesScope.of(context).api;
                        showDialog<void>(
                          context: context,
                          builder: (_) => _StaffAuditDialog(
                            load: () => api.staffUserAudit(staff.id),
                          ),
                        );
                      },
                    ),
                    if (staff.canDeactivate)
                      OutlinedButton(
                        key: const Key('details-deactivate'),
                        onPressed: () => _deactivate(staff),
                        child: Text(l10n.adminDeactivate),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class CreateStaffScreen extends StatefulWidget {
  const CreateStaffScreen({super.key});

  @override
  State<CreateStaffScreen> createState() => _CreateStaffScreenState();
}

class _CreateStaffScreenState extends State<CreateStaffScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  StaffRole? _staffRole;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy || !_form.currentState!.validate()) return;
    final services = ServicesScope.of(context);
    if (services.auth.user?.role != 'admin') return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await services.api.createStaff(
        CreateStaffRequest(
          name: _name.text,
          phone: normalizePakistaniMobile(_phone.text)!,
          role: _staffRole!,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).adminCreated)),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AdminPage(
        title: l10n.adminCreate,
        maxWidth: 640,
        body: SafarPanel(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('create-staff-name'),
                  controller: _name,
                  enabled: !_busy,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.adminName,
                    counterText: '',
                  ),
                  validator: (name) =>
                      name!.trim().isEmpty ? l10n.adminNameRequired : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('create-staff-phone'),
                  controller: _phone,
                  enabled: !_busy,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: l10n.loginPhoneLabel),
                  validator: (phone) => normalizePakistaniMobile(phone!) == null
                      ? l10n.loginPhoneInvalid
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<StaffRole>(
                  key: const Key('create-staff-role'),
                  isExpanded: true,
                  itemHeight: null,
                  decoration: InputDecoration(labelText: l10n.adminRole),
                  hint: Text(l10n.adminSelectRole),
                  items: [
                    for (final role in StaffRole.values)
                      DropdownMenuItem(
                        value: role,
                        child: Text(_role(l10n, role)),
                      ),
                  ],
                  onChanged: _busy ? null : (role) => _staffRole = role,
                  validator: (role) =>
                      role == null ? l10n.adminRoleRequired : null,
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  SafarNotice(
                    adminError(l10n, error, creating: true),
                    error: true,
                  ),
                ],
                const SizedBox(height: 16),
                if (_busy)
                  LinearProgressIndicator(semanticsLabel: l10n.loadingLabel),
                Wrap(
                  spacing: 12,
                  children: [
                    FilledButton(
                      key: const Key('create-staff-submit'),
                      onPressed: _busy ? null : _create,
                      child: Text(l10n.adminCreate),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(l10n.dashboardCancel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<StaffAccount?> _confirmDeactivation(
  BuildContext context,
  StaffAccount staff,
) async {
  final auth = ServicesScope.of(context).auth;
  if (auth.user?.role != 'admin' || !staff.canDeactivate) return null;
  final updated = await showDialog<StaffAccount>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeactivateStaffDialog(staff),
  );
  if (context.mounted && updated != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).adminDeactivated)),
    );
  }
  return updated;
}

class _DeactivateStaffDialog extends StatefulWidget {
  const _DeactivateStaffDialog(this.staff);

  final StaffAccount staff;

  @override
  State<_DeactivateStaffDialog> createState() => _DeactivateStaffDialogState();
}

class _DeactivateStaffDialogState extends State<_DeactivateStaffDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final services = ServicesScope.of(context);
    if (services.auth.user?.role != 'admin') return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await services.api.deactivateStaff(
        widget.staff.id,
        DeactivateStaffRequest(_reason.text),
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l10n.adminDeactivateTitle),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _displayName(l10n, widget.staff),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(_role(l10n, widget.staff.role)),
              const SizedBox(height: 12),
              Text(l10n.adminSessionWarning),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('staff-deactivation-reason'),
                controller: _reason,
                enabled: !_busy,
                minLines: 2,
                maxLines: 4,
                maxLength: 1000,
                validator: (value) =>
                    value!.trim().isEmpty ? l10n.adminReasonRequired : null,
                decoration: InputDecoration(
                  labelText: l10n.adminDeactivateReason,
                ),
              ),
              if (_error case final error?)
                SafarNotice(adminError(l10n, error), error: true),
              if (_busy)
                LinearProgressIndicator(semanticsLabel: l10n.loadingLabel),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            key: const Key('staff-deactivation-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(l10n.adminConfirmDeactivate),
          ),
        ],
      ),
    );
  }
}

class _StaffAuditDialog extends StatefulWidget {
  const _StaffAuditDialog({required this.load});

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
                      Text(
                        entry.action == 'deactivated'
                            ? '${l10n.adminActive} → ${l10n.adminInactive}'
                            : l10n.adminActive,
                      ),
                      if (entry.reason != null) Text(entry.reason!),
                      if (entry.actorUserId != null)
                        SelectableText(ltrIsolate(entry.actorUserId!)),
                      Text(
                        '${dates.formatMediumDate(entry.createdAt.toLocal())} · ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(entry.createdAt.toLocal()))}'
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
