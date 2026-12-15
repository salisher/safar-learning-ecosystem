import 'dart:async';

import 'package:flutter/material.dart';

import '../api/admin_models.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'admin_extensions_tabs.dart';
import 'admin_workspace.dart';
import 'admin_staff_screens.dart';
import 'admin_widgets.dart';
import 'color_blocks_page.dart';
import 'safar_theme.dart';
import 'settings_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  static const _sectionPreference = 'admin-section';
  static const _sections = {'staff', 'reviews', 'audit', 'content'};
  Future<StaffSummary>? _summary;
  bool _restoreStarted = false;
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = ServicesScope.of(context);
    if (services.auth.user?.role == 'admin') {
      _summary ??= services.api.staffSummary();
      if (!_restoreStarted) {
        _restoreStarted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_restore());
        });
      }
    }
  }

  Future<void> _restore() async {
    final section = await ServicesScope.of(context).dashboardPreferences
        .readChoice(_sectionPreference, _sections);
    if (mounted && !_opened && section != null) {
      await _openSection(section);
    }
  }

  Future<void> _openSection(String section) {
    final l10n = AppLocalizations.of(context);
    final page = switch (section) {
      'staff' => StaffDirectory(
        onChanged: () {
          if (mounted) _reload();
        },
      ),
      'reviews' => const _ReviewWorkspaceScreen(),
      'audit' => AdminPage(
        title: l10n.adminTabAudit,
        body: const AdminAuditTab(),
      ),
      'content' => AdminPage(
        title: l10n.adminTabContent,
        body: const AdminContentReviewTab(),
      ),
      _ => throw ArgumentError.value(section),
    };
    unawaited(
      ServicesScope.of(context).dashboardPreferences
          .write(_sectionPreference, section),
    );
    return _open(page);
  }

  void _reload() {
    setState(() {
      _summary = ServicesScope.of(context).api.staffSummary();
    });
  }

  Future<void> _open(Widget page) async {
    _opened = true;
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => page));
    if (mounted && changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ServicesScope.of(context).auth;
    final name = auth.user?.name;
    return AdminPage(
      title: l10n.dashboardAdmin,
      home: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarPanel(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Text(
              name == null || name.trim().isEmpty
                  ? l10n.dashboardAdminLanding
                  : l10n.adminWelcome(name),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 12),
          AdminWrap(
            minWidth: 255,
            children: [
              _AdminLink(
                key: const Key('admin-directory'),
                label: l10n.adminDirectory,
                icon: Icons.groups_outlined,
                onTap: () => _openSection('staff'),
              ),
              _AdminLink(
                key: const Key('admin-create'),
                label: l10n.adminCreate,
                icon: Icons.person_add_alt_outlined,
                onTap: () => _open(const CreateStaffScreen()),
              ),
              _AdminLink(
                key: const Key('admin-reviews'),
                label: l10n.adminReviews,
                icon: Icons.fact_check_outlined,
                onTap: () => _openSection('reviews'),
              ),
              _AdminLink(
                key: const Key('admin-tab-audit'),
                label: l10n.adminTabAudit,
                icon: Icons.manage_search_outlined,
                onTap: () => _openSection('audit'),
              ),
              _AdminLink(
                key: const Key('admin-tab-content'),
                label: l10n.adminTabContent,
                icon: Icons.library_books_outlined,
                onTap: () => _openSection('content'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.adminOverview,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 8),
          if (_summary case final summary?)
            AdminLoad(
              future: summary,
              onRetry: _reload,
              content: (s) => AdminWrap(
                minWidth: 170,
                children: [
                  for (final (label, value) in [
                    (l10n.adminTotal, s.total),
                    (l10n.adminActiveStaff, s.active),
                    (l10n.adminTeachers, s.teachers),
                    (l10n.adminTherapists, s.therapists),
                    (l10n.adminInactiveStaff, s.deactivated),
                  ])
                    SafarPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label),
                          Text(
                            MaterialLocalizations.of(context)
                                .formatDecimal(value),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => openSettings(context),
                icon: const Icon(Icons.settings_outlined),
                label: Text(l10n.settingsTitle),
              ),
              TextButton.icon(
                key: const Key('sign-out'),
                onPressed: auth.signOut,
                icon: const Icon(Icons.logout),
                label: Text(l10n.signOut),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminLink extends StatelessWidget {
  const _AdminLink({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left
                  : Icons.chevron_right,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ReviewWorkspaceScreen extends StatefulWidget {
  const _ReviewWorkspaceScreen();

  @override
  State<_ReviewWorkspaceScreen> createState() => _ReviewWorkspaceScreenState();
}

class _ReviewWorkspaceScreenState extends State<_ReviewWorkspaceScreen> {
  Future<ReviewWorkspace>? _workspace;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = ServicesScope.of(context);
    if (services.auth.user?.role == 'admin') {
      _workspace ??= services.api.adminReviewWorkspace();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final workspace = _workspace;
    return AdminPage(
      title: l10n.adminReviews,
      body: workspace == null
          ? const SizedBox.shrink()
          : AdminLoad(
              future: workspace,
              onRetry: () => setState(() {
                _workspace = ServicesScope.of(context).api
                    .adminReviewWorkspace();
              }),
              content: (review) =>
                  review.queues.any(
                    const {'safety_flags', 'support_signals'}.contains,
                  )
                  ? ApprovedReviews(queues: review.queues)
                  : SafarPanel(
                      child: Column(
                        children: [
                          const SafarMark(
                            Icons.fact_check_outlined,
                            SafarColors.mint,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            review.queues.isEmpty
                                ? l10n.adminNoQueues
                                : l10n.adminQueueUpdate,
                            style: Theme.of(context).textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          if (review.queues.isEmpty)
                            Text(
                              l10n.adminReviewApproval,
                              textAlign: TextAlign.center,
                            ),
                        ],
                      ),
                    ),
            ),
    );
  }
}
