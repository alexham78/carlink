import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// A card with a 2px AI-gradient border (the "padding trick"): a gradient-filled
/// outer container wraps an inner surface-coloured container.
class AiGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color innerColor;
  const AiGradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(17),
    this.radius = AppTokens.rCard,
    this.innerColor = AppTokens.surface,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        gradient: AppTokens.aiGradient,
        borderRadius: BorderRadius.circular(radius + 2),
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: innerColor,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );
  }
}
