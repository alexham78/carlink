import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Clips the AI gradient into text (for "For today" / "Your week, read by
/// Gemma" headings). Uses a ShaderMask so the glyphs themselves are painted
/// with the gradient.
class GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  const GradientText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => AppTokens.aiGradient.createShader(
          Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
      blendMode: BlendMode.srcIn,
      child: Text(text, style: style.copyWith(color: Colors.white)),
    );
  }
}

/// Gradient-clipped icon (the auto_awesome / shield sparkle in AI headings).
class GradientIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  const GradientIcon(this.icon, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => AppTokens.aiGradient.createShader(
          Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
      blendMode: BlendMode.srcIn,
      child: Icon(icon, size: size, color: Colors.white),
    );
  }
}

/// Small rounded badge with a solid AI-gradient fill and a dark icon on top —
/// the 28px "auto_awesome" chip used in nudge card headers.
class GradientIconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final double radius;
  const GradientIconBadge(this.icon,
      {super.key, this.size = 28, this.radius = 10});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTokens.aiGradient,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: size * 0.6, color: const Color(0xFF08122B)),
    );
  }
}
