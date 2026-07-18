import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../models/trip.dart';

/// Single source of truth: 60 days of history from assets + live-recorded trips.
/// Also the analytics layer the Gemma agent's tools call into. The agent only
/// ever receives the aggregates computed here — never raw polylines.
class TripStore extends ChangeNotifier {
  final List<Trip> _trips = [];
  double fuelPrice = 4.65;
  bool loaded = false;

  List<Trip> get trips => List.unmodifiable(_trips);

  Future<void> load() async {
    final raw = await rootBundle.loadString('assets/trips.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    fuelPrice = (data['fuel_price_usd_per_gal'] as num).toDouble();
    _trips
      ..clear()
      ..addAll((data['trips'] as List).map((t) => Trip.fromJson(t)));
    _trips.sort((a, b) => a.startTime.compareTo(b.startTime));
    loaded = true;
    notifyListeners();
  }

  void addLiveTrip(Trip t) {
    _trips.add(t);
    _trips.sort((a, b) => a.startTime.compareTo(b.startTime));
    notifyListeners();
  }

  int get nextId =>
      _trips.isEmpty ? 1 : _trips.map((t) => t.id).reduce((a, b) => a > b ? a : b) + 1;

  // ---------------------------------------------------------------- analytics

  List<Trip> inRange({int? lastDays}) {
    if (lastDays == null) return _trips;
    final cutoff = DateTime.now().subtract(Duration(days: lastDays));
    return _trips.where((t) => t.startTime.isAfter(cutoff)).toList();
  }

  Map<String, dynamic> getTrips({int lastDays = 7, String? tag}) {
    var list = inRange(lastDays: lastDays);
    if (tag != null && tag.isNotEmpty) {
      list = list.where((t) => t.tag == tag).toList();
    }
    final recent = list.length > 25 ? list.sublist(list.length - 25) : list;
    return {
      'count': list.length,
      'total_mi': _r(list.fold(0.0, (s, t) => s + t.distanceMi)),
      'total_hours': _r(list.fold(0.0, (s, t) => s + t.durationMin) / 60),
      'total_fuel_usd': _r(list.fold(0.0, (s, t) => s + t.fuelCostUsd)),
      'avg_mpg': _r(_avg(list.map((t) => t.mpg).toList())),
      'trips': recent.map((t) => t.toSummary()).toList(),
    };
  }

  Map<String, dynamic> getMpgTrend({int lastDays = 60}) {
    final list = inRange(lastDays: lastDays);
    // weekly buckets
    final buckets = <String, List<double>>{};
    for (final t in list) {
      final week =
          '${t.startTime.year}-W${((t.startTime.difference(DateTime(t.startTime.year)).inDays) ~/ 7 + 1).toString().padLeft(2, '0')}';
      buckets.putIfAbsent(week, () => []).add(t.mpg);
    }
    final weeks = buckets.keys.toList()..sort();
    final series = [
      for (final w in weeks)
        {'week': w, 'avg_mpg': _r(_avg(buckets[w]!))}
    ];
    final firstHalf = list.take(list.length ~/ 2).map((t) => t.mpg).toList();
    final secondHalf = list.skip(list.length ~/ 2).map((t) => t.mpg).toList();
    final idleFirst = list.take(list.length ~/ 2).map((t) => t.idleMin).toList();
    final idleSecond = list.skip(list.length ~/ 2).map((t) => t.idleMin).toList();
    return {
      'weekly': series,
      'first_half_avg_mpg': _r(_avg(firstHalf)),
      'second_half_avg_mpg': _r(_avg(secondHalf)),
      'change_pct': _r((_avg(secondHalf) - _avg(firstHalf)) / _avg(firstHalf) * 100),
      'avg_idle_min_first_half': _r(_avg(idleFirst)),
      'avg_idle_min_second_half': _r(_avg(idleSecond)),
    };
  }

  Map<String, dynamic> compareRoutes({String tag = 'commute_am'}) {
    final list = _trips.where((t) => t.tag == tag).toList();
    final byRoute = <String, List<Trip>>{};
    for (final t in list) {
      byRoute.putIfAbsent(t.routeName, () => []).add(t);
    }
    return {
      'routes': [
        for (final e in byRoute.entries)
          {
            'route': e.key,
            'trips': e.value.length,
            'avg_min': _r(_avg(e.value.map((t) => t.durationMin).toList())),
            'avg_mpg': _r(_avg(e.value.map((t) => t.mpg).toList())),
            'avg_fuel_usd': _r(_avg(e.value.map((t) => t.fuelCostUsd).toList())),
            'avg_hard_brakes': _r(_avg(
                e.value.map((t) => t.hardBrakingEvents.toDouble()).toList())),
          }
      ],
    };
  }

  Map<String, dynamic> getPlaceVisits({int lastDays = 60}) {
    final list = inRange(lastDays: lastDays);
    final counts = <String, int>{};
    for (final t in list) {
      if (t.destination != 'Home') {
        counts[t.destination] = (counts[t.destination] ?? 0) + 1;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {
      'visits': [
        for (final e in sorted) {'place': e.key, 'count': e.value}
      ],
    };
  }

  Map<String, dynamic> getVehicleHealth() {
    final list = _trips;
    final half = list.length ~/ 2;
    double avgOf(Iterable<Trip> ts, double Function(Trip) f) =>
        _avg(ts.map(f).toList());
    final first = list.take(half);
    final second = list.skip(half);
    return {
      'long_term_fuel_trim_pct': {
        'first_half': _r(avgOf(first, (t) => t.obd.longTermFuelTrimPct)),
        'second_half': _r(avgOf(second, (t) => t.obd.longTermFuelTrimPct)),
        'note': 'rising positive LTFT suggests lean condition (e.g. intake/air filter restriction or vacuum leak)',
      },
      'coolant_warmup_s': {
        'first_half': _r(avgOf(first, (t) => t.obd.coolantWarmupS.toDouble())),
        'second_half': _r(avgOf(second, (t) => t.obd.coolantWarmupS.toDouble())),
      },
      'battery_v': {
        'first_half': _r(avgOf(first, (t) => t.obd.batteryV)),
        'second_half': _r(avgOf(second, (t) => t.obd.batteryV)),
      },
    };
  }

  /// Personal behavioral patterns — the insights a cloud app could never be
  /// trusted with. Departure habits, running-late detection, lifestyle trends.
  Map<String, dynamic> getBehavioralPatterns() {
    final am = _trips.where((t) => t.tag == 'commute_am').toList();

    // Departure time by weekday (minutes after 7:00)
    final byDay = <int, List<double>>{};
    for (final t in am) {
      byDay.putIfAbsent(t.startTime.weekday, () => []).add(
          (t.startTime.hour - 7) * 60 + t.startTime.minute.toDouble());
    }
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
    final departures = [
      for (var d = 1; d <= 5; d++)
        if (byDay[d] != null)
          {
            'day': names[d - 1],
            'avg_departure':
                '7:${_avg(byDay[d]!).round().toString().padLeft(2, '0')}',
          }
    ];

    // Running-late signature: departures after 7:50 vs before
    bool isLate(Trip t) =>
        t.startTime.hour > 7 ||
        (t.startTime.hour == 7 && t.startTime.minute >= 50);
    final late = am.where(isLate).toList();
    final early = am.where((t) => !isLate(t)).toList();
    final lateBrakes =
        _avg(late.map((t) => t.hardBrakingEvents.toDouble()).toList());
    final earlyBrakes =
        _avg(early.map((t) => t.hardBrakingEvents.toDouble()).toList());
    final lateMpg = _avg(late.map((t) => t.mpg).toList());
    final earlyMpg = _avg(early.map((t) => t.mpg).toList());

    // Gym habit trend (first half vs second half of the window)
    final gym = _trips
        .where((t) => t.destination == 'Gym')
        .toList();
    final mid = _splitByMidpoint(gym);

    return {
      'avg_departure_by_weekday': departures,
      'running_late_signature': {
        'late_departures_after_750': late.length,
        'hard_brakes_when_late': _r(lateBrakes),
        'hard_brakes_when_on_time': _r(earlyBrakes),
        'mpg_when_late': _r(lateMpg),
        'mpg_when_on_time': _r(earlyMpg),
        'note':
            'compare braking + mpg when departing late vs on time; late departures also correlate with choosing the faster/thirstier route',
      },
      'gym_visits': {
        'first_half_of_period': mid.$1,
        'second_half_of_period': mid.$2,
      },
      'lapsed_routines': getLapsedRoutines()['lapsed'],
    };
  }

  /// Places the user used to visit on a rhythm that have gone quiet —
  /// e.g. "you haven't driven to Mom & Dad's in 40 days; it used to be
  /// most Sundays". Detection: ≥2 visits, and the time since the last
  /// visit is at least 2× the typical gap between visits (and ≥14 days).
  Map<String, dynamic> getLapsedRoutines() {
    final byDest = <String, List<Trip>>{};
    for (final t in _trips) {
      if (t.destination != 'Home') {
        byDest.putIfAbsent(t.destination, () => []).add(t);
      }
    }
    final now = DateTime.now();
    final lapsed = <Map<String, dynamic>>[];
    for (final e in byDest.entries) {
      final visits = e.value..sort((a, b) => a.startTime.compareTo(b.startTime));
      if (visits.length < 2) continue;
      final gaps = <double>[
        for (var i = 1; i < visits.length; i++)
          visits[i].startTime.difference(visits[i - 1].startTime).inHours / 24.0
      ];
      gaps.sort();
      final typicalGap = gaps[gaps.length ~/ 2]; // median
      final daysSince =
          now.difference(visits.last.startTime).inHours / 24.0;
      if (daysSince >= 14 && daysSince >= 2 * typicalGap) {
        lapsed.add({
          'place': e.key,
          'days_since_last_visit': daysSince.round(),
          'typical_gap_days': _r(typicalGap),
          'visits_in_period': visits.length,
        });
      }
    }
    lapsed.sort((a, b) => (b['days_since_last_visit'] as int)
        .compareTo(a['days_since_last_visit'] as int));
    return {'lapsed': lapsed};
  }

  (int, int) _splitByMidpoint(List<Trip> list) {
    if (_trips.isEmpty) return (0, 0);
    final midpoint = _trips[_trips.length ~/ 2].startTime;
    final a = list.where((t) => t.startTime.isBefore(midpoint)).length;
    final b = list.where((t) => !t.startTime.isBefore(midpoint)).length;
    return (a, b);
  }

  /// Real-world fuel market context. Public data flowing IN — no personal
  /// data goes out. Mocked feed for the MVP (production: GasBuddy/EIA API,
  /// cached on the home node). Includes repriced route economics so advice
  /// adapts as prices move.
  Map<String, dynamic> getFuelContext() {
    const current = 5.12; // spiked from 4.65 baseline — the demo story
    const sixWeeksAgo = 4.65;
    // Compare the user's usual (most-driven) commute route against the most
    // fuel-efficient alternative — derived from data, not hardcoded names.
    final am = (compareRoutes(tag: 'commute_am')['routes'] as List)
        .cast<Map<String, dynamic>>();
    Map<String, dynamic>? usual, cheapest;
    for (final r in am) {
      if (usual == null || (r['trips'] as int) > (usual['trips'] as int)) {
        usual = r;
      }
      if (cheapest == null ||
          (r['avg_fuel_usd'] as double) < (cheapest['avg_fuel_usd'] as double)) {
        cheapest = r;
      }
    }
    double monthly(Map<String, dynamic>? r, double price) => r == null
        ? 0
        : _r((r['avg_fuel_usd'] as double) / fuelPrice * price * 21);
    final savings = _r(monthly(usual, current) - monthly(cheapest, current));
    return {
      'local_avg_price_usd_gal': current,
      'six_weeks_ago': sixWeeksAgo,
      'change_pct': _r((current - sixWeeksAgo) / sixWeeksAgo * 100),
      'trend': 'rising',
      'cheapest_nearby': {
        'station': 'Costco Tustin (member fuel)',
        'price': 4.79,
        'note': 'on the user\'s regular Saturday route'
      },
      'route_economics_at_current_price': {
        'usual_route': usual?['route'],
        'usual_route_monthly_fuel_usd': monthly(usual, current),
        'cheapest_route': cheapest?['route'],
        'cheapest_route_monthly_fuel_usd': monthly(cheapest, current),
        'monthly_savings_if_switching': savings,
        'note':
            'commute fuel cost assumes ~21 workdays/mo; savings grow as prices rise',
      },
    };
  }

  /// The civic showpiece: aggregate, k-anonymous-style road segment summary.
  /// No trip IDs, no timestamps of individual trips, no endpoints.
  Map<String, dynamic> exportAnonymizedSegment({String route = ''}) {
    var list = _trips
        .where((t) => t.routeName == route && t.tag == 'commute_am')
        .toList();
    if (list.isEmpty) {
      // Unknown/empty route: fall back to the user's highest-risk segment
      // (most hard braking) so a generic "report for the city" always works.
      final byRoute = <String, List<Trip>>{};
      for (final t in _trips.where((t) => t.tag == 'commute_am')) {
        byRoute.putIfAbsent(t.routeName, () => []).add(t);
      }
      if (byRoute.isEmpty) return {'error': 'no commute data recorded'};
      final worst = byRoute.entries.reduce((a, b) =>
          _avg(a.value.map((t) => t.hardBrakingEvents.toDouble()).toList()) >
                  _avg(b.value.map((t) => t.hardBrakingEvents.toDouble()).toList())
              ? a
              : b);
      route = worst.key;
      list = worst.value;
    }
    return {
      'road_segment': route,
      'time_window': '07:40-08:15 weekdays',
      'sample_trips': list.length,
      'avg_speed_mph': _r(_avg(list.map((t) => t.avgSpeedMph).toList())),
      'hard_braking_events_per_trip':
          _r(_avg(list.map((t) => t.hardBrakingEvents.toDouble()).toList())),
      'contains_pii': false,
      'raw_gps_included': false,
    };
  }

  bool _isLateAm(Trip t) =>
      t.startTime.hour > 7 || (t.startTime.hour == 7 && t.startTime.minute >= 50);

  int _minuteOfDay(Trip t) => t.startTime.hour * 60 + t.startTime.minute;

  /// "The late tax": extra fuel spent on late-departure morning commutes vs
  /// on-time ones, projected across ~21 workdays/month. Also returns how many
  /// minutes later, on average, the late days actually leave.
  Map<String, dynamic> getLateTax() {
    final am = _trips.where((t) => t.tag == 'commute_am').toList();
    final late = am.where(_isLateAm).toList();
    final onTime = am.where((t) => !_isLateAm(t)).toList();
    if (late.isEmpty || onTime.isEmpty) {
      return {'monthly_usd': 0.0, 'late_count': late.length, 'computable': false};
    }
    final lateFuel = _avg(late.map((t) => t.fuelCostUsd).toList());
    final onTimeFuel = _avg(onTime.map((t) => t.fuelCostUsd).toList());
    final lateDep = _avg(late.map((t) => _minuteOfDay(t).toDouble()).toList());
    final onTimeDep =
        _avg(onTime.map((t) => _minuteOfDay(t).toDouble()).toList());
    return {
      'monthly_usd': _r((lateFuel - onTimeFuel) * 21),
      'late_count': late.length,
      'on_time_count': onTime.length,
      'avg_fuel_late': _r(lateFuel),
      'avg_fuel_on_time': _r(onTimeFuel),
      'minutes_later': _r(lateDep - onTimeDep),
      'computable': true,
    };
  }

  /// Hard-braking "stress signature": how much harder you brake on the days you
  /// leave late vs on time. Returns the ratio plus the two averages so the UI
  /// can draw a mini bar chart.
  Map<String, dynamic> getStressSignature() {
    final am = _trips.where((t) => t.tag == 'commute_am').toList();
    final late = am.where(_isLateAm).toList();
    final onTime = am.where((t) => !_isLateAm(t)).toList();
    final lateBrakes =
        _avg(late.map((t) => t.hardBrakingEvents.toDouble()).toList());
    final onTimeBrakes =
        _avg(onTime.map((t) => t.hardBrakingEvents.toDouble()).toList());
    return {
      'brakes_when_late': _r(lateBrakes),
      'brakes_when_on_time': _r(onTimeBrakes),
      'ratio': _r(onTimeBrakes == 0 ? 0 : lateBrakes / onTimeBrakes),
    };
  }

  /// Gym cadence: visits in the most recent 7 days vs the prior 7 days.
  Map<String, dynamic> getGymStreak() {
    final now = DateTime.now();
    final gym = _trips.where((t) => t.destination == 'Gym').toList();
    int between(DateTime a, DateTime b) =>
        gym.where((t) => t.startTime.isAfter(a) && !t.startTime.isAfter(b)).length;
    final recent = between(now.subtract(const Duration(days: 7)), now);
    final prior = between(now.subtract(const Duration(days: 14)),
        now.subtract(const Duration(days: 7)));
    return {
      'recent': recent,
      'prior': prior,
      'trend': recent > prior
          ? 'up'
          : recent < prior
              ? 'down'
              : 'steady',
    };
  }

  /// A weekly routine: a destination whose visits overwhelmingly land on one
  /// weekday (e.g. Kura Sushi on Fridays). Returns null if no place is at least
  /// [minVisits] visits and [threshold] concentrated on a single weekday.
  Map<String, dynamic>? getWeeklyRoutine(
      {int minVisits = 4, double threshold = 0.8}) {
    const names = [
      'Mondays',
      'Tuesdays',
      'Wednesdays',
      'Thursdays',
      'Fridays',
      'Saturdays',
      'Sundays'
    ];
    final byDest = <String, List<Trip>>{};
    for (final t in _trips) {
      if (t.destination == 'Home' || t.destination == 'Office') continue;
      byDest.putIfAbsent(t.destination, () => []).add(t);
    }
    Map<String, dynamic>? best;
    for (final e in byDest.entries) {
      if (e.value.length < minVisits) continue;
      final byDay = <int, int>{};
      for (final t in e.value) {
        byDay[t.startTime.weekday] = (byDay[t.startTime.weekday] ?? 0) + 1;
      }
      final top = byDay.entries.reduce((a, b) => a.value >= b.value ? a : b);
      final share = top.value / e.value.length;
      if (share >= threshold) {
        if (best == null || e.value.length > (best['count'] as int)) {
          best = {
            'place': e.key,
            'weekday': names[top.key - 1],
            'count': e.value.length,
            'share': _r(share * 100),
          };
        }
      }
    }
    return best;
  }

  double _avg(List<double> xs) =>
      xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
  double _r(double x) => (x * 10).round() / 10;
}
