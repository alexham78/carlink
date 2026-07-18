// Smoke tests for Odyssey.
//
// TripStore.load() reads from rootBundle assets, which isn't available in a
// plain unit test, so instead we construct a Trip from a JSON fixture and
// verify parsing plus a computed summary field. This exercises the model and
// the analytics-facing summary without touching asset loading.

import 'package:flutter_test/flutter_test.dart';

import 'package:odyssey/models/trip.dart';

void main() {
  const fixture = {
    'id': 42,
    'start_time': '2026-07-17T07:45:00',
    'end_time': '2026-07-17T08:10:00',
    'origin': 'Home',
    'destination': 'Work',
    'route_name': 'Main St (241 SB)',
    'tag': 'commute_am',
    'distance_mi': 12.5,
    'duration_min': 25.0,
    'avg_speed_mph': 30.0,
    'max_speed_mph': 65.0,
    'mpg': 28.4,
    'fuel_gal': 0.44,
    'fuel_cost_usd': 2.05,
    'idle_min': 1.2,
    'hard_braking_events': 3,
    'obd': {
      'avg_rpm': 1800,
      'coolant_warmup_s': 150,
      'battery_v': 14.1,
      'long_term_fuel_trim_pct': 7.5,
      'avg_throttle_pct': 18.5,
    },
    'polyline': [
      [33.72, -117.85],
      [33.73, -117.86],
    ],
  };

  test('Trip.fromJson parses fields and polyline', () {
    final trip = Trip.fromJson(Map<String, dynamic>.from(fixture));

    expect(trip.id, 42);
    expect(trip.origin, 'Home');
    expect(trip.destination, 'Work');
    expect(trip.distanceMi, 12.5);
    expect(trip.hardBrakingEvents, 3);
    expect(trip.obd.longTermFuelTrimPct, 7.5);
    expect(trip.polyline.length, 2);
    expect(trip.polyline.first.latitude, 33.72);
    expect(trip.live, isFalse);
  });

  test('Trip.toSummary omits the polyline and formats the date', () {
    final trip = Trip.fromJson(Map<String, dynamic>.from(fixture));
    final summary = trip.toSummary();

    expect(summary.containsKey('polyline'), isFalse);
    expect(summary['id'], 42);
    expect(summary['from'], 'Home');
    expect(summary['to'], 'Work');
    expect(summary['mi'], 12.5);
    expect(summary['date'], '2026-07-17T07:45');
    // Non-live trips must not leak a 'live' key into the agent-facing summary.
    expect(summary.containsKey('live'), isFalse);
  });
}
