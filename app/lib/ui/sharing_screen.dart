import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/dashboard_models.dart';
import '../api/models.dart';
import '../auth/phone.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'child_edit_screen.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'dashboard_widgets.dart';

void openSharing(BuildContext context, ChildSummary child) {
  Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => SharingScreen(child: child)));
}

class SharingScreen extends StatefulWidget {
  const SharingScreen({super.key, required this.child});
  final ChildSummary child;

  @override
  State<SharingScreen> createState() => _SharingScreenState();
}

class _SharingScreenState extends State<SharingScreen>
    with WidgetsBindingObserver {
  Future<List<CareTeamMember>>? _members;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _members ??= _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<List<CareTeamMember>> _load() =>
      ServicesScope.of(context).api.careTeam(widget.child.id);
  void _refresh() => setState(() {
    _members = _load();
    _error = null;
  });

  Future<void> _editConsent() async {
    final changed = await openChildEdit(context, widget.child);
    if (mounted && changed == true) _refresh();
  }

  Future<void> _grant() async {
    final api = ServicesScope.of(context).api;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _GrantDialog(
        save: (role, phone) => api.grantCareTeam(widget.child.id, role, phone),
      ),
    );
    if (mounted && result == true) _refresh();
  }

  Future<void> _revoke(CareTeamMember member) async {
    final api = ServicesScope.of(context).api;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.dashboardRevoke),
        content: Text(l10n.dashboardRevokeConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.dashboardRevoke),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.revokeCareTeam(widget.child.id, member.id);
      if (mounted) _refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(CareTeamMember member) async {
    final api = ServicesScope.of(context).api;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.dashboardGrant),
        content: Text(l10n.dashboardRestoreConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.dashboardGrant),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.restoreCareTeam(widget.child.id, member.id);
      if (mounted) _refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Collapse historical revoked/re-granted rows into one current card per
  /// staff account & role so a re-shared teacher does not appear twice.
  List<CareTeamMember> _latestPerPerson(List<CareTeamMember> members) {
    final byKey = <(String, String), CareTeamMember>{};
    for (final member in members) {
      final identity = member.userId ?? member.name ?? member.id;
      final key = (identity, member.role);
      final current = byKey[key];
      if (current == null || current.revoked || !member.revoked) {
        byKey[key] = member;
      }
    }
    return byKey.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorBlocksPage(
      title: l10n.dashboardSharing,
      subtitle: Text(widget.child.name),
      onBack: Navigator.of(context).pop,
      body: DashboardLoad(
        future: _members,
        onRetry: _refresh,
        content: (rawMembers) {
          final members = _latestPerPerson(rawMembers);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BigButton(
                label: l10n.dashboardGrant,
                onPressed: _busy ? null : _grant,
              ),
              TextButton(
                onPressed: _busy ? null : _editConsent,
                child: Text(l10n.dashboardSharingConsent),
              ),
              if (_error case final error?)
                SafarNotice(switch (error) {
                  ApiException(statusCode: 409) =>
                    l10n.dashboardTeacherConsentOff,
                  ApiException(statusCode: 404) => l10n.dashboardStaffNotFound,
                  _ => apiErrorMessage(l10n, error),
                }, error: true),
              if (members.isEmpty) SafarNotice(l10n.dashboardNoShares),
              for (final member in members)
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        title: Text(
                          member.name ?? dashboardRole(l10n, member.role),
                        ),
                        subtitle: Text(
                          '${dashboardRole(l10n, member.role)} · ${member.revoked
                              ? l10n.dashboardRevoked
                              : member.active
                              ? l10n.dashboardAccessOn
                              : l10n.dashboardAccessPaused}',
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: member.revoked
                            ? TextButton(
                                key: ValueKey('restore-${member.id}'),
                                onPressed: _busy
                                    ? null
                                    : () => _restore(member),
                                child: Text(l10n.dashboardGrant),
                              )
                            : TextButton(
                                key: ValueKey('revoke-${member.id}'),
                                onPressed: _busy ? null : () => _revoke(member),
                                child: Text(l10n.dashboardRevoke),
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _GrantDialog extends StatefulWidget {
  const _GrantDialog({required this.save});
  final Future<void> Function(String, String) save;

  @override
  State<_GrantDialog> createState() => _GrantDialogState();
}

class _GrantDialogState extends State<_GrantDialog> {
  final _phone = TextEditingController();
  String _role = 'teacher';
  bool _busy = false;
  bool _invalid = false;
  ApiException? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phone = normalizePakistaniMobile(_phone.text);
    if (phone == null) {
      setState(() => _invalid = true);
      return;
    }
    setState(() {
      _busy = true;
      _invalid = false;
      _error = null;
    });
    try {
      await widget.save(_role, phone);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = e;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.dashboardGrant),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _role,
            items: [
              DropdownMenuItem(
                value: 'teacher',
                child: Text(l10n.dashboardTeacher),
              ),
              DropdownMenuItem(
                value: 'therapist',
                child: Text(l10n.dashboardTherapist),
              ),
            ],
            onChanged: _busy ? null : (value) => setState(() => _role = value!),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('share-phone'),
            controller: _phone,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: l10n.dashboardStaffPhone,
              errorText: _invalid ? l10n.loginPhoneInvalid : null,
            ),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            SafarNotice(switch (error.statusCode) {
              409 => l10n.dashboardTeacherConsentOff,
              404 => l10n.dashboardStaffNotFound,
              _ => apiErrorMessage(l10n, error),
            }, error: true),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : Navigator.of(context).pop,
          child: Text(l10n.dashboardCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(l10n.dashboardGrant),
        ),
      ],
    );
  }
}
