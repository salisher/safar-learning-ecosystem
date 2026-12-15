import 'package:flutter/material.dart';

/// CONTENT: placeholder avatars (a coloured circle and a stock icon) until the real
/// character art exists. Keys come from `GET /onboarding/options`.
class AvatarBadge extends StatelessWidget {
  const AvatarBadge({
    super.key,
    required this.avatar,
    this.size = 56,
    this.monochrome = false,
  });

  final String? avatar;
  final double size;
  final bool monochrome;

  static const _looks = <String, (Color, IconData)>{
    'fox': (Color(0xFFE07A2E), Icons.pets),
    'owl': (Color(0xFF8D6E63), Icons.nightlight_round),
    'panda': (Color(0xFF546E7A), Icons.circle_outlined),
    'robot': (Color(0xFF5C6BC0), Icons.smart_toy_outlined),
    'star': (Color(0xFFF2B705), Icons.star_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final (color, icon) =
        _looks[avatar] ??
        (Theme.of(context).colorScheme.secondary, Icons.person_outline);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: monochrome ? Theme.of(context).colorScheme.surface : color,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: monochrome
              ? Theme.of(context).colorScheme.onSurface
              : Colors.white,
          size: size * 0.55,
        ),
      ),
    );
  }
}
