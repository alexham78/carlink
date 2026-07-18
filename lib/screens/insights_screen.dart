import 'package:flutter/material.dart';
import '../services/gemma_agent.dart';
import '../services/nudge_prefs.dart';
import '../services/trip_store.dart';
import '../theme/app_tokens.dart';
import '../util/ui_util.dart';
import '../widgets/ai_gradient.dart';
import '../widgets/ai_gradient_card.dart';
import '../widgets/section_card.dart';

class InsightsScreen extends StatelessWidget {
  final TripStore store;
  final GemmaAgent agent;
  const InsightsScreen({super.key, required this.store, required this.agent});

  String _weekSummary(Map<String, dynamic> lateTax, Map<String, dynamic> stress,
      Map<String, dynamic> gym) {
    final parts = <String>[];
    if (lateTax['computable'] == true && (lateTax['monthly_usd'] as double) > 0) {
      parts.add(
          'late mornings are quietly costing about \$${(lateTax['monthly_usd'] as double).toStringAsFixed(0)}/mo');
    }
    final ratio = stress['ratio'] as double;
    if (ratio > 1) {
      parts.add('you brake $ratio× harder when you\'re rushing');
    }
    final trend = gym['trend'] as String;
    if (trend == 'up') {
      parts.add('your gym habit is picking back up');
    } else if (trend == 'down') {
      parts.add('the gym has been quieter than usual');
    }
    if (parts.isEmpty) return 'A steady week — nothing unusual in your driving.';
    final joined = parts.length == 1
        ? parts.first
        : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
    return 'A steadier week — $joined.';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final lateTax = store.getLateTax();
        final stress = store.getStressSignature();
        final gym = store.getGymStreak();
        final health = store.getVehicleHealth();
        final trim = health['long_term_fuel_trim_pct'] as Map<String, dynamic>;
        final visits =
            (store.getPlaceVisits()['visits'] as List).cast<Map<String, dynamic>>();
        // Top social/errand place (skip the workplace) for "People & places".
        final topPlace = visits.firstWhere(
            (v) => v['place'] != 'Office',
            orElse: () => visits.isEmpty ? {'place': '—', 'count': 0} : visits.first);
        final routine = store.getWeeklyRoutine();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            children: [
              Row(children: [
                Text('Insights',
                    style: AppTokens.sora(size: 24, weight: FontWeight.w700)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                      color: AppTokens.surfaceContainer,
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.lock_rounded,
                        size: 14, color: AppTokens.primary),
                    const SizedBox(width: 5),
                    Text('Private',
                        style: AppTokens.manrope(
                            size: 11,
                            weight: FontWeight.w700,
                            color: AppTokens.onSurfaceVariant)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),

              // 1. Your week, read by Gemma
              AiGradientCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const GradientIconBadge(Icons.auto_awesome_rounded),
                      const SizedBox(width: 9),
                      Flexible(
                        child: GradientText('Your week, read by Gemma',
                            style: AppTokens.sora(
                                size: 14, weight: FontWeight.w700)),
                      ),
                    ]),
                    const SizedBox(height: 11),
                    Text(_weekSummary(lateTax, stress, gym),
                        style: AppTokens.manrope(size: 14, height: 1.5)),
                  ],
                ),
              ),
              const SizedBox(height: 13),

              // 2. The late tax
              if (lateTax['computable'] == true)
                _LateTaxCard(lateTax: lateTax),
              if (lateTax['computable'] == true) const SizedBox(height: 13),

              // 3. People & places
              _PeoplePlacesCard(place: topPlace),
              const SizedBox(height: 13),

              // 3b. Lapsed routine — the cheeky "maybe call them" nudge,
              // dismissible ("don't remind me" trains the on-device prefs).
              for (final lapse in (store.getLapsedRoutines()['lapsed'] as List)
                  .cast<Map<String, dynamic>>()
                  .take(1))
                _LapsedRoutineCard(lapse: lapse),

              // 4. Two half cards
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _GymStreakCard(gym: gym)),
                    const SizedBox(width: 13),
                    Expanded(child: _StressCard(stress: stress)),
                  ],
                ),
              ),
              const SizedBox(height: 13),

              // 5. Long-term OBD trend
              _ObdTrendCard(
                trim: trim,
                onAsk: () => openChat(context, agent,
                    question: 'Why is my fuel economy dropping?'),
              ),

              // 6. Routine (only if honestly computable)
              if (routine != null) ...[
                const SizedBox(height: 13),
                _RoutineCard(routine: routine),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _LateTaxCard extends StatelessWidget {
  final Map<String, dynamic> lateTax;
  const _LateTaxCard({required this.lateTax});
  @override
  Widget build(BuildContext context) {
    final usd = (lateTax['monthly_usd'] as double);
    final minutesLater = (lateTax['minutes_later'] as double).abs();
    return SectionCard(
      color: AppTokens.tertiaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.schedule_rounded,
                size: 16, color: AppTokens.onTertiaryContainer),
            const SizedBox(width: 7),
            Text('THE LATE TAX',
                style: AppTokens.manrope(
                        size: 11,
                        weight: FontWeight.w800,
                        color: AppTokens.onTertiaryContainer)
                    .copyWith(letterSpacing: 0.8)),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('\$${usd.toStringAsFixed(0)}',
                style: AppTokens.sora(
                    size: 42,
                    weight: FontWeight.w700,
                    color: AppTokens.onTertiaryContainer,
                    height: 1)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('/ month, wasted',
                  style: AppTokens.manrope(
                      size: 14,
                      weight: FontWeight.w600,
                      color: AppTokens.onTertiaryContainer)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
              'Leaving about ${minutesLater.round()} min earlier on late days would save this in fuel and brake wear.',
              style: AppTokens.manrope(
                  size: 13,
                  height: 1.45,
                  color: AppTokens.onTertiaryContainer)),
        ],
      ),
    );
  }
}

class _PeoplePlacesCard extends StatelessWidget {
  final Map<String, dynamic> place;
  const _PeoplePlacesCard({required this.place});
  @override
  Widget build(BuildContext context) {
    final name = place['place'] as String;
    final count = place['count'] as int;
    final cadenceDays = count == 0 ? 0 : (60 / count).round();
    return SectionCard(
      color: AppTokens.primaryContainer,
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(25)),
          child: Icon(destinationIcon(name),
              size: 26, color: AppTokens.onPrimaryContainer),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PEOPLE & PLACES',
                  style: AppTokens.manrope(
                          size: 11,
                          weight: FontWeight.w800,
                          color: AppTokens.onPrimaryContainer)
                      .copyWith(letterSpacing: 0.8)),
              const SizedBox(height: 3),
              Text('$name is your top stop',
                  style: AppTokens.sora(
                      size: 15,
                      weight: FontWeight.w700,
                      color: AppTokens.onPrimaryContainer)),
              const SizedBox(height: 3),
              Text(
                  '$count visits · about every $cadenceDays days',
                  style: AppTokens.manrope(
                      size: 12, color: AppTokens.onPrimaryContainer)),
            ],
          ),
        ),
      ]),
    );
  }
}

class _GymStreakCard extends StatelessWidget {
  final Map<String, dynamic> gym;
  const _GymStreakCard({required this.gym});
  @override
  Widget build(BuildContext context) {
    final recent = gym['recent'] as int;
    final prior = gym['prior'] as int;
    final trend = gym['trend'] as String;
    final up = trend == 'up';
    final steady = trend == 'steady';
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTokens.primary, width: 5)),
            alignment: Alignment.center,
            child: Text('$recent×',
                style: AppTokens.sora(size: 16, weight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          Text('Gym streak',
              style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
          const SizedBox(height: 2),
          Row(children: [
            Icon(
                up
                    ? Icons.trending_up_rounded
                    : steady
                        ? Icons.trending_flat_rounded
                        : Icons.trending_down_rounded,
                size: 14,
                color: up ? AppTokens.positive : AppTokens.warn),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                  steady
                      ? 'same as last week'
                      : '${up ? 'up' : 'down'} from $prior× last week',
                  style: AppTokens.manrope(
                      size: 12, color: AppTokens.onSurfaceVariant)),
            ),
          ]),
        ],
      ),
    );
  }
}

class _StressCard extends StatelessWidget {
  final Map<String, dynamic> stress;
  const _StressCard({required this.stress});
  @override
  Widget build(BuildContext context) {
    final onTime = stress['brakes_when_on_time'] as double;
    final late = stress['brakes_when_late'] as double;
    final ratio = stress['ratio'] as double;
    final maxV = (late > onTime ? late : onTime).clamp(0.1, 100);
    double h(double v) => 14 + (v / maxV) * 38;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 52,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _bar(h(onTime * .7), AppTokens.outline),
                const SizedBox(width: 5),
                _bar(h(onTime), AppTokens.outline),
                const SizedBox(width: 5),
                _bar(h((onTime + late) / 2), AppTokens.outline),
                const SizedBox(width: 5),
                _bar(h(late), AppTokens.warn),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text('Stress signature',
              style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('$ratio× braking when late',
              style: AppTokens.manrope(
                  size: 12, color: AppTokens.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _bar(double height, Color color) => Container(
        width: 12,
        height: height,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(4)),
      );
}

class _ObdTrendCard extends StatelessWidget {
  final Map<String, dynamic> trim;
  final VoidCallback onAsk;
  const _ObdTrendCard({required this.trim, required this.onAsk});
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: AppTokens.warn.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.build_rounded,
              size: 22, color: AppTokens.warn),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your engine, over time',
                  style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
              const SizedBox(height: 3),
              RichText(
                text: TextSpan(
                  style: AppTokens.manrope(
                      size: 13,
                      height: 1.45,
                      color: AppTokens.onSurfaceVariant),
                  children: [
                    const TextSpan(
                        text: 'Your engine has been quietly compensating '
                            'for something — likely a '),
                    const TextSpan(
                        text: 'dirty air filter',
                        style: TextStyle(
                            color: AppTokens.onSurface,
                            fontWeight: FontWeight.w800)),
                    TextSpan(
                        text: '. A \$15 fix now beats worse mileage later. '
                            '(Sensor detail: fuel trim '
                            '+${trim['first_half']}% → +${trim['second_half']}%.)'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: onAsk,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('Ask Gemma why',
                      style: AppTokens.manrope(
                          size: 13,
                          weight: FontWeight.w700,
                          color: AppTokens.primary)),
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppTokens.primary),
                ]),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  final Map<String, dynamic> routine;
  const _RoutineCard({required this.routine});
  @override
  Widget build(BuildContext context) {
    final place = routine['place'] as String;
    final weekday = routine['weekday'] as String;
    final count = routine['count'] as int;
    return SectionCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: AppTokens.secondaryContainer,
              borderRadius: BorderRadius.circular(14)),
          child: Icon(destinationIcon(place),
              size: 22, color: AppTokens.onSecondaryContainer),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('A weekly ritual',
                  style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
              const SizedBox(height: 3),
              RichText(
                text: TextSpan(
                  style: AppTokens.manrope(
                      size: 13,
                      height: 1.45,
                      color: AppTokens.onSurfaceVariant),
                  children: [
                    TextSpan(
                        text: '$place on $weekday',
                        style: const TextStyle(
                            color: AppTokens.onSurface,
                            fontWeight: FontWeight.w800)),
                    TextSpan(
                        text:
                            ' — $count trips, and every one landed on the same day.'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// The cheeky "maybe call them" card: a place you used to visit on a rhythm
/// has gone quiet. Dismissible via the ⋯ menu — choices persist on-device
/// (NudgePrefs) so the app learns which nudges you want.
class _LapsedRoutineCard extends StatefulWidget {
  final Map<String, dynamic> lapse;
  const _LapsedRoutineCard({required this.lapse});
  @override
  State<_LapsedRoutineCard> createState() => _LapsedRoutineCardState();
}

class _LapsedRoutineCardState extends State<_LapsedRoutineCard> {
  static const _category = 'lapsed_routine';
  bool _visible = false;

  String get _place => widget.lapse['place'] as String;

  @override
  void initState() {
    super.initState();
    NudgePrefs.isHidden(_category, _place).then((hidden) {
      if (mounted && !hidden) setState(() => _visible = true);
    });
  }

  void _dismiss({required bool wholeCategory}) async {
    if (wholeCategory) {
      await NudgePrefs.hideCategory(_category);
    } else {
      await NudgePrefs.hidePlace(_category, _place);
    }
    if (!mounted) return;
    setState(() => _visible = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppTokens.surfaceContainerHigh,
      behavior: SnackBarBehavior.floating,
      content: Text(
        wholeCategory
            ? 'Got it — fewer nudges like this. Your preference stays on-device.'
            : 'Okay, no more reminders about $_place. Saved on-device.',
        style: AppTokens.manrope(size: 13, color: AppTokens.onSurface),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final days = widget.lapse['days_since_last_visit'] as int;
    final gap = (widget.lapse['typical_gap_days'] as double).round();
    final isParents = _place.toLowerCase().contains('mom') ||
        _place.toLowerCase().contains('dad');
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: SectionCard(
        color: AppTokens.primaryContainer,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(22)),
            child: const Icon(Icons.favorite_rounded,
                size: 22, color: AppTokens.onPrimaryContainer),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('IT\'S BEEN A WHILE',
                    style: AppTokens.manrope(
                            size: 11,
                            weight: FontWeight.w800,
                            color: AppTokens.onPrimaryContainer)
                        .copyWith(letterSpacing: 0.8)),
                const SizedBox(height: 4),
                Text(
                    '$days days since you drove to $_place',
                    style: AppTokens.sora(
                        size: 15,
                        weight: FontWeight.w700,
                        color: AppTokens.onPrimaryContainer)),
                const SizedBox(height: 3),
                Text(
                    isParents
                        ? 'You used to go about every $gap days. Maybe call them?'
                        : 'You used to go about every $gap days.',
                    style: AppTokens.manrope(
                        size: 12,
                        color:
                            AppTokens.onPrimaryContainer.withValues(alpha: .85))),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded,
                color: AppTokens.onPrimaryContainer),
            color: AppTokens.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            onSelected: (v) => _dismiss(wholeCategory: v == 'category'),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'place',
                child: Text('Don\'t remind me about $_place',
                    style: AppTokens.manrope(size: 13)),
              ),
              PopupMenuItem(
                value: 'category',
                child: Text('Fewer nudges like this',
                    style: AppTokens.manrope(size: 13)),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}
