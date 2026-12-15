import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'common.dart';
import 'safar_theme.dart';

class ColorBlocksPage extends StatelessWidget {
  const ColorBlocksPage({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.details,
    this.onBack,
    this.languageSwitch = true,
    this.maxWidth = 780,
  });

  final String title;
  final Widget body;
  final Widget? subtitle;
  final Widget? details;
  final VoidCallback? onBack;
  final bool languageSwitch;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final calm =
        ServicesScope.maybeOf(context)?.comfort.prefs.calmMode ?? false;
    return Theme(
      data: calm
          ? (rtl ? SafarTheme.urduCalm : SafarTheme.latinCalm)
          : (rtl ? SafarTheme.urdu : SafarTheme.latin),
      child: Builder(
        builder: (context) {
          final type = Theme.of(context).textTheme;
          return Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                if (!calm)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRect(child: CustomPaint(painter: _Corners())),
                    ),
                  ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 560;
                      final gutter = compact ? 16.0 : 32.0;
                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // The two end slots keep the wordmark centred in
                                // both reading directions and leave the switch 48px.
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 56,
                                      child: onBack == null
                                          ? null
                                          : BackButton(onPressed: onBack),
                                    ),
                                    Expanded(
                                      child: Center(
                                        child: Wrap(
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          alignment: WrapAlignment.center,
                                          spacing: 4,
                                          children: [
                                            Text(
                                              AppLocalizations.of(context)
                                                  .appTitle,
                                              style: type.headlineMedium,
                                              textAlign: TextAlign.center,
                                            ),
                                            const ExcludeSemantics(
                                              child: CustomPaint(
                                                size: Size(24, 22),
                                                painter: _Sprout(),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 56,
                                      child: languageSwitch
                                          ? const LanguageSwitch()
                                          : null,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: compact
                                        ? type.headlineLarge
                                        : type.displaySmall,
                                  ),
                                ),
                                if (subtitle case final subtitle?) ...[
                                  const SizedBox(height: 4),
                                  DefaultTextStyle.merge(
                                    style: type.bodyMedium,
                                    textAlign: TextAlign.center,
                                    child: subtitle,
                                  ),
                                ],
                                if (details case final details?) ...[
                                  const SizedBox(height: 8),
                                  details,
                                ],
                                SizedBox(height: compact ? 20 : 28),
                                body,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SafarPanel extends StatelessWidget {
  const SafarPanel({
    super.key,
    required this.child,
    this.color = SafarColors.paper,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    child: Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 560 ? 16 : 24),
      child: child,
    ),
  );
}

class SafarMark extends StatelessWidget {
  const SafarMark(this.icon, this.color, {super.key});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: Container(
        width: 84,
        height: 76,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Icon(icon, size: 44, color: SafarColors.navy),
      ),
    ),
  );
}

class SafarNotice extends StatelessWidget {
  const SafarNotice(this.message, {super.key, this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: SafarPanel(
      color: error ? SafarColors.errorSurface : SafarColors.mint,
      child: Text(
        message,
        style: TextStyle(color: error ? SafarColors.error : SafarColors.navy),
      ),
    ),
  );
}

class _Corners extends CustomPainter {
  const _Corners();

  @override
  void paint(Canvas canvas, Size size) {
    final inset = math.max(0.0, (size.width - 780) / 2);
    final radius = math.min(145.0, inset + size.width * .10);
    final paint = Paint();
    canvas.drawCircle(
      Offset.zero,
      radius * .92,
      paint..color = SafarColors.yellow,
    );
    canvas.drawCircle(
      Offset(size.width, 0),
      radius,
      paint..color = SafarColors.coral,
    );
    canvas.drawCircle(
      Offset(0, size.height),
      radius * .82,
      paint..color = SafarColors.lavender,
    );
    canvas.drawCircle(
      Offset(size.width, size.height),
      radius,
      paint..color = SafarColors.teal,
    );
  }

  @override
  bool shouldRepaint(_Corners oldDelegate) => false;
}

class _Sprout extends CustomPainter {
  const _Sprout();

  @override
  void paint(Canvas canvas, Size size) {
    final leaves = Path()
      ..moveTo(12, 19)
      ..cubicTo(2, 18, 0, 9, 3, 3)
      ..cubicTo(10, 2, 14, 11, 12, 19)
      ..moveTo(14, 19)
      ..cubicTo(12, 10, 18, 4, 23, 5)
      ..cubicTo(25, 12, 20, 18, 14, 19);
    canvas.drawPath(leaves, Paint()..color = SafarColors.yellow);
  }

  @override
  bool shouldRepaint(_Sprout oldDelegate) => false;
}
