import 'package:latlong2/latlong.dart';

class Obd {
  final int avgRpm;
  final int coolantWarmupS;
  final double batteryV;
  final double longTermFuelTrimPct;
  final double avgThrottlePct;

  Obd({
    required this.avgRpm,
    required this.coolantWarmupS,
    required this.batteryV,
    required this.longTermFuelTrimPct,
    required this.avgThrottlePct,
  });

  factory Obd.fromJson(Map<String, dynamic> j) => Obd(
        avgRpm: (j['avg_rpm'] as num).toInt(),
        coolantWarmupS: (j['coolant_warmup_s'] as num).toInt(),
        batteryV: (j['battery_v'] as num).toDouble(),
        longTermFuelTrimPct: (j['long_term_fuel_trim_pct'] as num).toDouble(),
        avgThrottlePct: (j['avg_throttle_pct'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'avg_rpm': avgRpm,
        'coolant_warmup_s': coolantWarmupS,
        'battery_v': batteryV,
        'long_term_fuel_trim_pct': longTermFuelTrimPct,
        'avg_throttle_pct': avgThrottlePct,
      };
}

class Trip {
  final int id;
  final DateTime startTime;
  final DateTime endTime;
  final String origin;
  final String destination;
  final String routeName;
  final String tag;
  final double distanceMi;
  final double durationMin;
  final double avgSpeedMph;
  final double maxSpeedMph;
  final double mpg;
  final double fuelGal;
  final double fuelCostUsd;
  final double idleMin;
  final int hardBrakingEvents;
  final Obd obd;
  final List<LatLng> polyline;
  final bool live;

  Trip({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.origin,
    required this.destination,
    required this.routeName,
    required this.tag,
    required this.distanceMi,
    required this.durationMin,
    required this.avgSpeedMph,
    required this.maxSpeedMph,
    required this.mpg,
    required this.fuelGal,
    required this.fuelCostUsd,
    required this.idleMin,
    required this.hardBrakingEvents,
    required this.obd,
    required this.polyline,
    this.live = false,
  });

  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
        id: (j['id'] as num).toInt(),
        startTime: DateTime.parse(j['start_time']),
        endTime: DateTime.parse(j['end_time']),
        origin: j['origin'],
        destination: j['destination'],
        routeName: j['route_name'],
        tag: j['tag'] ?? '',
        distanceMi: (j['distance_mi'] as num).toDouble(),
        durationMin: (j['duration_min'] as num).toDouble(),
        avgSpeedMph: (j['avg_speed_mph'] as num).toDouble(),
        maxSpeedMph: (j['max_speed_mph'] as num).toDouble(),
        mpg: (j['mpg'] as num).toDouble(),
        fuelGal: (j['fuel_gal'] as num).toDouble(),
        fuelCostUsd: (j['fuel_cost_usd'] as num).toDouble(),
        idleMin: (j['idle_min'] as num).toDouble(),
        hardBrakingEvents: (j['hard_braking_events'] as num).toInt(),
        obd: Obd.fromJson(j['obd']),
        polyline: (j['polyline'] as List)
            .map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()))
            .toList(),
        live: j['live'] == true,
      );

  /// Compact summary WITHOUT the polyline — this is what the agent sees.
  Map<String, dynamic> toSummary() => {
        'id': id,
        'date': startTime.toIso8601String().substring(0, 16),
        'from': origin,
        'to': destination,
        'route': routeName,
        'mi': distanceMi,
        'min': durationMin,
        'mpg': mpg,
        'fuel_usd': fuelCostUsd,
        'idle_min': idleMin,
        'hard_brakes': hardBrakingEvents,
        if (live) 'live': true,
      };
}
