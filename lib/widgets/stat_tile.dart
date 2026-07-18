import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// A compact stat tile: big Sora value over a small onVariant label.
/// Used in the Home week-glance row and the Trips month-stats row.
class StatTile extends StatelessWidget {
  final String value;
  final String label;
  final double valueSize;
  const StatTile(
      {super.key,
      required this.value,
      required this.label,
      this.valueSize = 22});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppTokens.surfaceContainer,
          borderRadius: BorderRadius.circular(AppTokens.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: AppTokens.sora(size: valueSize, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label,
                style: AppTokens.manrope(
                    size: 11,
                    weight: FontWeight.w600,
                    color: AppTokens.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
