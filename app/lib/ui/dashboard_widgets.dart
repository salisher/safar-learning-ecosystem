import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import 'common.dart';
import 'color_blocks_page.dart';

class DashboardLoad<T> extends StatelessWidget {
  const DashboardLoad({
    super.key,
    required this.future,
    required this.onRetry,
    required this.content,
  });

  final Future<T>? future;
  final VoidCallback onRetry;
  final Widget Function(T) content;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: CircularProgressIndicator(semanticsLabel: l10n.loadingLabel),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafarNotice(
                error is ApiException &&
                        const {403, 404}.contains(error.statusCode)
                    ? l10n.dashboardAccessChanged
                    : apiErrorMessage(l10n, error),
                error: true,
              ),
              const SizedBox(height: 12),
              BigButton(label: l10n.tryAgain, onPressed: onRetry),
            ],
          );
        }
        return content(snapshot.requireData);
      },
    );
  }
}

String dashboardRole(AppLocalizations l10n, String role) => switch (role) {
  'teacher' => l10n.dashboardTeacher,
  'therapist' => l10n.dashboardTherapist,
  _ => l10n.dashboardAdmin,
};

String assignmentSummary(BuildContext context, PracticeAssignment assignment) {
  final l10n = AppLocalizations.of(context);
  final status = assignment.completed
      ? l10n.week1Complete
      : l10n.dashboardAssigned;
  final due = assignment.dueDate;
  if (due == null) return status;
  return '$status · ${l10n.dashboardDueDate}: ${MaterialLocalizations.of(context).formatMediumDate(due)}';
}
