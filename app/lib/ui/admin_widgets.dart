import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.title,
    required this.body,
    this.home = false,
    this.maxWidth = 1040,
  });
  final String title;
  final Widget body;
  final bool home;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ColorBlocksPage(
    title: title,
    maxWidth: maxWidth,
    onBack: home ? null : () => Navigator.maybePop(context),
    body: ServicesScope.of(context).auth.user?.role == 'admin'
        ? body
        : SafarNotice(
            AppLocalizations.of(context).adminRestricted,
            error: true,
          ),
  );
}

class AdminWrap extends StatelessWidget {
  const AdminWrap({super.key, required this.minWidth, required this.children});
  final double minWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 12.0;
      final count = ((constraints.maxWidth + gap) / (minWidth + gap))
          .floor()
          .clamp(1, children.length);
      final width = (constraints.maxWidth - (count - 1) * gap) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class AdminLoad<T> extends StatelessWidget {
  const AdminLoad({
    super.key,
    required this.future,
    required this.onRetry,
    required this.content,
  });
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T) content;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: future,
      builder: (_, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.loadingLabel,
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafarNotice(adminError(l10n, snapshot.error!), error: true),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: onRetry,
                  child: Text(l10n.tryAgain),
                ),
              ),
            ],
          );
        }
        return content(snapshot.requireData);
      },
    );
  }
}

String adminError(
  AppLocalizations l10n,
  Object error, {
  bool creating = false,
}) {
  return switch (error is ApiException ? error.statusCode : null) {
    400 || 422 => l10n.adminInvalid,
    401 || 403 => l10n.adminRestricted,
    404 => l10n.adminMissing,
    409 => creating ? l10n.adminDuplicate : l10n.adminCannotDeactivate,
    _ => apiErrorMessage(l10n, error),
  };
}
