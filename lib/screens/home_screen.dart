import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/gemma_agent.dart';
import '../services/tracking_service.dart';
import '../services/trip_store.dart';
import '../theme/app_tokens.dart';
import '../util/ui_util.dart';
import '../widgets/ai_gradient.dart';
import '../widgets/ai_gradient_card.dart';
import '../widgets/section_card.dart';
import '../widgets/stat_tile.dart';
import 'trip_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  final TripStore store;
  final TrackingService tracker;
  final GemmaAgent agent;
  final VoidCallback onOpenInsights;
  const HomeScreen({
    super.key,
    required this.store,
    required this.tracker,
    required this.agent,
    required this.onOpenInsights,
  });

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning, Alex';
    if (h < 18) return 'Good afternoon, Alex';
    return 'Good evening, Alex';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([store, tracker]),
      builder: (context, _) {
        final week = store.getTrips(lastDays: 7);
        final fuel = store.getFuelContext();
        final health = store.getVehicleHealth();
        final trim = health['long_term_fuel_trim_pct'] as Map<String, dynamic>;
        final rising =
            (trim['second_half'] as double) > (trim['first_half'] as double) + 2;
        final lastTrip = store.trips.isEmpty ? null : store.trips.last;

        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Greeting header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                child: Row(children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(),
                          style: AppTokens.sora(
                              size: 22, weight: FontWeight.w700)),
                      const SizedBox(height: 1),
                      Text(DateFormat('EEE, MMM d').format(DateTime.now()),
                          style: AppTokens.manrope(
                              size: 12,
                              weight: FontWeight.w600,
                              color: AppTokens.onSurfaceVariant)),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                        color: AppTokens.secondaryContainer,
                        shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text('A',
                        style: AppTokens.sora(
                            size: 14,
                            weight: FontWeight.w700,
                            color: AppTokens.onSecondaryContainer)),
                  ),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                  children: [
                    if (tracker.recording) ...[
                      _LiveCard(tracker: tracker),
                      const SizedBox(height: 14),
                    ],
                    _NudgeCard(
                        fuel: fuel,
                        onWhy: () => openChat(context, agent,
                            question:
                                'Gas prices are up — what should I change?')),
                    const SizedBox(height: 14),
                    Row(children: [
                      StatTile(
                          value: '${(week['total_mi'] as double).round()}',
                          label: 'miles · 7d'),
                      const SizedBox(width: 9),
                      StatTile(
                          value: '${(week['avg_mpg'] as double).round()}',
                          label: 'avg mpg'),
                      const SizedBox(width: 9),
                      StatTile(
                          value:
                              '\$${(week['total_fuel_usd'] as double).round()}',
                          label: 'fuel'),
                    ]),
                    const SizedBox(height: 14),
                    _HealthAlert(
                        rising: rising,
                        trim: trim,
                        onTap: rising
                            ? () => openChat(context, agent,
                                question:
                                    "What's going on with my engine? Explain it in plain language and tell me what to do about it.")
                            : onOpenInsights),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text('Last trip',
                          style:
                              AppTokens.sora(size: 15, weight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 12),
                    if (lastTrip != null) _LastTripRow(trip: lastTrip),
                  ],
                ),
              ),
              // Persistent ask-bar
              _AskBar(onTap: () => openChat(context, agent)),
            ],
          ),
        );
      },
    );
  }
}

class _NudgeCard extends StatelessWidget {
  final Map<String, dynamic> fuel;
  final VoidCallback onWhy;
  const _NudgeCard({required this.fuel, required this.onWhy});

  @override
  Widget build(BuildContext context) {
    final changePct = (fuel['change_pct'] as double);
    final cheapest = fuel['cheapest_nearby'] as Map<String, dynamic>;
    final econ =
        fuel['route_economics_at_current_price'] as Map<String, dynamic>;
    final savings = (econ['monthly_savings_if_switching'] as double);
    final cheapestRoute = econ['cheapest_route'] as String?;

    return AiGradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const GradientIconBadge(Icons.auto_awesome_rounded),
            const SizedBox(width: 9),
            GradientText('For today',
                style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
            const Spacer(),
            Text('on-device',
                style: AppTokens.manrope(
                    size: 11,
                    weight: FontWeight.w600,
                    color: AppTokens.onSurfaceVariant)),
          ]),
          const SizedBox(height: 11),
          RichText(
            text: TextSpan(
              style: AppTokens.manrope(size: 14, height: 1.5),
              children: [
                const TextSpan(text: 'Gas is up '),
                TextSpan(
                    text: '${changePct.round()}%',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const TextSpan(text: ' this week. Cheapest fuel near you is '),
                TextSpan(
                    text:
                        '${cheapest['station']} at \$${cheapest['price']}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                if (cheapestRoute != null && savings > 0) ...[
                  const TextSpan(
                      text: '. Switching your morning commute to '),
                  TextSpan(
                      text: cheapestRoute,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(
                      text: ' saves about \$${savings.round()}/mo.',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ] else
                  const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                  color: AppTokens.secondaryContainer,
                  borderRadius: BorderRadius.circular(20)),
              child: Text('Route me there',
                  style: AppTokens.manrope(
                      size: 13,
                      weight: FontWeight.w700,
                      color: AppTokens.onSecondaryContainer)),
            ),
            const SizedBox(width: 9),
            InkWell(
              onTap: onWhy,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Text('Why?',
                    style: AppTokens.manrope(
                        size: 13,
                        weight: FontWeight.w700,
                        color: AppTokens.primary)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _HealthAlert extends StatelessWidget {
  final bool rising;
  final Map<String, dynamic> trim;
  final VoidCallback onTap;
  const _HealthAlert(
      {required this.rising, required this.trim, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      radius: AppTokens.rCard,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: (rising ? AppTokens.warn : AppTokens.positive)
                  .withValues(alpha: .16),
              borderRadius: BorderRadius.circular(14)),
          child: Icon(rising ? Icons.warning_rounded : Icons.check_circle_rounded,
              color: rising ? AppTokens.warn : AppTokens.positive, size: 22),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Vehicle health',
                  style: AppTokens.manrope(size: 14, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                  rising
                      ? 'Your engine is working harder than it used to — possibly a dirty air filter'
                      : 'Everything looks normal',
                  style: AppTokens.manrope(
                      size: 12, color: AppTokens.onSurfaceVariant)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded,
            color: AppTokens.onSurfaceVariant),
      ]),
    );
  }
}

class _LastTripRow extends StatelessWidget {
  final Trip trip;
  const _LastTripRow({required this.trip});
  @override
  Widget build(BuildContext context) {
    final f = DateFormat('EEE h:mm a');
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.rTile),
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => TripDetailScreen(trip: trip))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: AppTokens.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(15)),
            child: Icon(destinationIcon(trip.destination),
                color: AppTokens.primary, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${trip.origin} → ${trip.destination}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTokens.manrope(size: 14, weight: FontWeight.w700)),
                const SizedBox(height: 1),
                Text(
                    '${f.format(trip.startTime)} · ${trip.distanceMi} mi · ${trip.mpg} mpg',
                    style: AppTokens.manrope(
                        size: 12, color: AppTokens.onSurfaceVariant)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: AppTokens.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class _AskBar extends StatelessWidget {
  final VoidCallback onTap;
  const _AskBar({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 9, 9, 9),
          decoration: BoxDecoration(
              color: AppTokens.surfaceContainer,
              border: Border.all(color: AppTokens.outlineVariant),
              borderRadius: BorderRadius.circular(28)),
          child: Row(children: [
            const GradientIcon(Icons.auto_awesome_rounded, size: 22),
            const SizedBox(width: 11),
            Expanded(
              child: Text('Ask Gemma about your driving…',
                  style: AppTokens.manrope(
                      size: 14, color: AppTokens.onSurfaceVariant)),
            ),
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                  color: AppTokens.primary, shape: BoxShape.circle),
              child: const Icon(Icons.arrow_upward_rounded,
                  color: AppTokens.onPrimary, size: 20),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LiveCard extends StatelessWidget {
  final TrackingService tracker;
  const _LiveCard({required this.tracker});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: AppTokens.primaryContainer,
            borderRadius: BorderRadius.circular(AppTokens.rCard)),
        child: Row(children: [
          const _PulsingDot(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Recording trip',
                      style: AppTokens.manrope(
                          size: 14,
                          weight: FontWeight.w700,
                          color: AppTokens.onPrimaryContainer)),
                  Text(
                      '${tracker.liveDistanceMi.toStringAsFixed(2)} mi · ${tracker.liveSpeedMph.toStringAsFixed(0)} mph',
                      style: AppTokens.manrope(
                          size: 12, color: AppTokens.onPrimaryContainer)),
                ]),
          ),
          FilledButton(
            onPressed: tracker.stopAndSave,
            style: FilledButton.styleFrom(
                backgroundColor: AppTokens.primary,
                foregroundColor: AppTokens.onPrimary),
            child: const Text('End trip'),
          ),
        ]),
      );
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .3, end: 1.0).animate(_c),
        child: const Icon(Icons.circle, color: Color(0xFFFF6B6B), size: 14),
      );
}
