import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// A plain rounded surface-container card — the workhorse container used across
/// Insights and You. Optionally tappable.
class SectionCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  const SectionCard({
    super.key,
    required this.child,
    this.color = AppTokens.surfaceContainer,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppTokens.rCard,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}

/// A small uppercase section label ("This week", "Privacy & data").
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: AppTokens.manrope(
            size: 12,
            weight: FontWeight.w800,
            color: AppTokens.onSurfaceVariant)
            .copyWith(letterSpacing: 0.6),
      );
}
