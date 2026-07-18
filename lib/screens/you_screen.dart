import 'package:flutter/material.dart';
import '../services/gemma_agent.dart';
import '../theme/app_tokens.dart';
import '../util/ui_util.dart';
import '../widgets/ai_gradient.dart';
import '../widgets/ai_gradient_card.dart';
import '../widgets/section_card.dart';

class YouScreen extends StatefulWidget {
  final GemmaAgent agent;
  const YouScreen({super.key, required this.agent});

  @override
  State<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends State<YouScreen> {
  bool _nudges = true;

  void _erase() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTokens.surfaceContainerHigh,
        title: Text('Erase all driving history?',
            style: AppTokens.sora(size: 17, weight: FontWeight.w700)),
        content: Text(
            'This would permanently delete every trip stored on this device. '
            '(Disabled in this demo build.)',
            style: AppTokens.manrope(
                size: 14, color: AppTokens.onSurfaceVariant, height: 1.4)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: AppTokens.manrope(
                      weight: FontWeight.w700,
                      color: AppTokens.onSurfaceVariant))),
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Erase',
                  style: AppTokens.manrope(
                      weight: FontWeight.w700, color: AppTokens.warn))),
        ],
      ),
    );
  }

  void _toast(String msg) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(msg),
            backgroundColor: AppTokens.surfaceContainerHigh),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('You',
                style: AppTokens.sora(size: 24, weight: FontWeight.w700)),
          ),

          // Profile header
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                    color: AppTokens.secondaryContainer,
                    shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text('A',
                    style: AppTokens.sora(
                        size: 22,
                        weight: FontWeight.w700,
                        color: AppTokens.onSecondaryContainer)),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Alex',
                      style:
                          AppTokens.sora(size: 18, weight: FontWeight.w700)),
                  const SizedBox(height: 1),
                  Text('Driving with Odyssey since 2026',
                      style: AppTokens.manrope(
                          size: 12,
                          weight: FontWeight.w600,
                          color: AppTokens.onSurfaceVariant)),
                ],
              ),
            ]),
          ),
          const SizedBox(height: 13),

          // Vehicle card
          SectionCard(
            child: Column(children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: AppTokens.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.directions_car_rounded,
                      size: 24, color: AppTokens.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('2019 Honda Civic',
                          style: AppTokens.sora(
                              size: 15, weight: FontWeight.w700)),
                      Text('68,204 mi · Silver',
                          style: AppTokens.manrope(
                              size: 12, color: AppTokens.onSurfaceVariant)),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              const Divider(height: 1, color: AppTokens.outlineVariant),
              const SizedBox(height: 14),
              Row(children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: AppTokens.positive, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text('OBD dongle connected (simulated)',
                    style:
                        AppTokens.manrope(size: 13, weight: FontWeight.w600)),
                const Spacer(),
                Text('14.1 V · nominal',
                    style: AppTokens.manrope(
                        size: 12, color: AppTokens.onSurfaceVariant)),
              ]),
            ]),
          ),
          const SizedBox(height: 13),

          // Privacy pledge (AI gradient border)
          AiGradientCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const GradientIcon(Icons.shield_rounded, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Everything stays on this device',
                        style: AppTokens.sora(
                            size: 15, weight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 9),
                Text(
                    'Your locations, routines and OBD data are never uploaded. '
                    'Gemma reasons over them locally.',
                    style: AppTokens.manrope(
                        size: 13,
                        height: 1.5,
                        color: AppTokens.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 10),
            child: SectionLabel('Privacy & data'),
          ),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _ListRow(
                icon: Icons.ios_share_rounded,
                label: 'Share an anonymized road report',
                onTap: () => openChat(context, widget.agent,
                    question: 'Generate a road-safety report for the city'),
              ),
              const _RowDivider(),
              _ListRow(
                icon: Icons.download_rounded,
                label: 'Export my data',
                onTap: () => _toast('Export is disabled in this demo build.'),
              ),
              const _RowDivider(),
              _ListRow(
                icon: Icons.delete_rounded,
                label: 'Erase all driving history',
                danger: true,
                onTap: _erase,
              ),
            ]),
          ),
          const SizedBox(height: 16),

          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 10),
            child: SectionLabel('Settings'),
          ),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _ListRow(
                icon: Icons.straighten_rounded,
                label: 'Units',
                trailing: Text('Miles · mpg',
                    style: AppTokens.manrope(
                        size: 13, color: AppTokens.onSurfaceVariant)),
                onTap: () => _toast('Only imperial units in this demo build.'),
              ),
              const _RowDivider(),
              _ListRow(
                icon: Icons.notifications_rounded,
                label: 'Gemma nudges',
                trailing: Switch(
                  value: _nudges,
                  activeThumbColor: AppTokens.onPrimary,
                  activeTrackColor: AppTokens.primary,
                  onChanged: (v) => setState(() => _nudges = v),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  final bool danger;
  final VoidCallback? onTap;
  const _ListRow({
    required this.icon,
    required this.label,
    this.trailing,
    this.danger = false,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final color = danger ? AppTokens.warn : AppTokens.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(children: [
          Icon(icon,
              size: 22,
              color: danger ? AppTokens.warn : AppTokens.onSurfaceVariant),
          const SizedBox(width: 14),
          Expanded(
            child: Text(label,
                style: AppTokens.manrope(
                    size: 14, weight: FontWeight.w600, color: color)),
          ),
          trailing ??
              const Icon(Icons.chevron_right_rounded,
                  size: 20, color: AppTokens.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();
  @override
  Widget build(BuildContext context) => const Divider(
      height: 1, thickness: 1, color: AppTokens.outlineVariant, indent: 52);
}
