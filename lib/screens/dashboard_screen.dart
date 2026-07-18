import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/trip_store.dart';
import '../services/tracking_service.dart';
import 'trip_detail_screen.dart';

class DashboardScreen extends StatelessWidget {
  final TripStore store;
  final TrackingService tracker;
  const DashboardScreen(
      {super.key, required this.store, required this.tracker});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([store, tracker]),
      builder: (context, _) {
        final week = store.getTrips(lastDays: 7);
        final trend = store.getMpgTrend();
        final recent = store.trips.reversed.take(12).toList();
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                const Icon(Icons.route, color: Color(0xFF34D399)),
                const SizedBox(width: 8),
                Text('CarLink',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                _PrivacyChip(),
              ]),
              const SizedBox(height: 12),
              if (tracker.recording) _LiveCard(tracker: tracker),
              _StatsRow(week: week),
              const SizedBox(height: 12),
              _Card(
                title: 'Fuel economy — weekly',
                footer:
                    '${(trend['change_pct'] as double).toStringAsFixed(1)}% vs. start of period',
                footerColor: (trend['change_pct'] as double) < 0
                    ? Colors.orangeAccent
                    : Colors.greenAccent,
                child: SizedBox(height: 140, child: _MpgChart(trend: trend)),
              ),
              const SizedBox(height: 12),
              _HealthCard(store: store),
              const SizedBox(height: 12),
              Text('Recent trips',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              ...recent.map((t) => _TripTile(trip: t)),
            ],
          ),
        );
      },
    );
  }
}

class _PrivacyChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: const Color(0xFF34D399).withValues(alpha: .15),
            borderRadius: BorderRadius.circular(20)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock, size: 13, color: Color(0xFF34D399)),
          SizedBox(width: 4),
          Text('On-device',
              style: TextStyle(fontSize: 12, color: Color(0xFF34D399))),
        ]),
      );
}

class _LiveCard extends StatelessWidget {
  final TrackingService tracker;
  const _LiveCard({required this.tracker});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFF14532D),
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const _PulsingDot(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Recording trip',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              Text(
                  '${tracker.liveDistanceMi.toStringAsFixed(2)} mi · ${tracker.liveSpeedMph.toStringAsFixed(0)} mph'),
            ]),
          ),
          FilledButton.tonal(
              onPressed: tracker.stopAndSave, child: const Text('End trip')),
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
        child: const Icon(Icons.circle, color: Colors.redAccent, size: 14),
      );
}

class _StatsRow extends StatelessWidget {
  final Map<String, dynamic> week;
  const _StatsRow({required this.week});
  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
                color: const Color(0xFF111A2E),
                borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Text(value,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              Text(label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[400])),
            ]),
          ),
        );
    return Row(children: [
      stat('trips / 7d', '${week['count']}'),
      stat('miles', '${week['total_mi']}'),
      stat('hours', '${week['total_hours']}'),
      stat('fuel \$', '${week['total_fuel_usd']}'),
    ]);
  }
}

class _Card extends StatelessWidget {
  final String title;
  final Widget child;
  final String? footer;
  final Color? footerColor;
  const _Card(
      {required this.title, required this.child, this.footer, this.footerColor});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFF111A2E),
            borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          child,
          if (footer != null) ...[
            const SizedBox(height: 6),
            Text(footer!,
                style: TextStyle(fontSize: 12, color: footerColor)),
          ]
        ]),
      );
}

class _MpgChart extends StatelessWidget {
  final Map<String, dynamic> trend;
  const _MpgChart({required this.trend});
  @override
  Widget build(BuildContext context) {
    final weekly = trend['weekly'] as List;
    final spots = [
      for (var i = 0; i < weekly.length; i++)
        FlSpot(i.toDouble(), (weekly[i]['avg_mpg'] as num).toDouble())
    ];
    return LineChart(LineChartData(
      gridData: const FlGridData(show: false),
      titlesData: const FlTitlesData(show: false),
      borderData: FlBorderData(show: false),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: const Color(0xFF34D399),
          barWidth: 3,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
              show: true, color: const Color(0xFF34D399).withValues(alpha: .12)),
        ),
      ],
    ));
  }
}

class _HealthCard extends StatelessWidget {
  final TripStore store;
  const _HealthCard({required this.store});
  @override
  Widget build(BuildContext context) {
    final h = store.getVehicleHealth();
    final trim = h['long_term_fuel_trim_pct'] as Map<String, dynamic>;
    final rising =
        (trim['second_half'] as double) > (trim['first_half'] as double) + 2;
    return _Card(
      title: 'Vehicle health',
      child: Row(children: [
        Icon(rising ? Icons.warning_amber : Icons.check_circle,
            color: rising ? Colors.orangeAccent : Colors.greenAccent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            rising
                ? 'Long-term fuel trim rising (${trim['first_half']}% → ${trim['second_half']}%). Possible air-filter restriction — ask Gemma why.'
                : 'All OBD trends nominal.',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ]),
    );
  }
}

class _TripTile extends StatelessWidget {
  final Trip trip;
  const _TripTile({required this.trip});
  @override
  Widget build(BuildContext context) {
    final f = DateFormat('EEE MMM d, h:mm a');
    return Card(
      color: trip.live ? const Color(0xFF14532D) : const Color(0xFF111A2E),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(trip.live ? Icons.fiber_manual_record : Icons.directions_car,
            color: trip.live ? Colors.redAccent : const Color(0xFF34D399)),
        title: Text('${trip.origin} → ${trip.destination}',
            style: const TextStyle(fontSize: 14)),
        subtitle: Text(
            '${f.format(trip.startTime)} · ${trip.distanceMi} mi · ${trip.mpg} mpg',
            style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => TripDetailScreen(trip: trip))),
      ),
    );
  }
}
