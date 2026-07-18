import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../models/trip.dart';
import 'trip_store.dart';

/// Records real GPS fixes (from the emulator's GPX playback or a real phone)
/// point-by-point, auto-detects trip start/stop, pairs each fix with a
/// simulated OBD tick, and appends the finished trip to the store.
class TrackingService extends ChangeNotifier {
  final TripStore store;
  TrackingService(this.store);

  StreamSubscription<Position>? _sub;
  final List<Position> _points = [];
  bool recording = false;
  bool listening = false;
  DateTime? _tripStart;
  DateTime? _lastMoving;
  double _hardBrakes = 0;
  double? _prevSpeed;
  DateTime? _prevTs;
  final _rng = Random();

  static const _startSpeedMps = 4.0; // ~9 mph
  static const _stopAfter = Duration(seconds: 45);

  List<LatLng> get livePolyline =>
      _points.map((p) => LatLng(p.latitude, p.longitude)).toList();
  double _derivedSpeedMps = 0;
  double get liveSpeedMph => _derivedSpeedMps * 2.23694;
  double get liveDistanceMi {
    double m = 0;
    for (var i = 1; i < _points.length; i++) {
      m += Geolocator.distanceBetween(
          _points[i - 1].latitude, _points[i - 1].longitude,
          _points[i].latitude, _points[i].longitude);
    }
    return m / 1609.34;
  }

  Future<void> start() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return;
    }
    listening = true;
    notifyListeners();
    _sub = Geolocator.getPositionStream(
      locationSettings:
          const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 3),
    ).listen(_onFix);
  }

  Position? _lastFix;

  void _onFix(Position pos) {
    // Emulator GPX playback often reports speed=0 — derive it from
    // consecutive fixes when the reported value is missing/zero.
    double speed = max(0.0, pos.speed);
    if (speed < 0.5 && _lastFix != null) {
      final dt =
          pos.timestamp.difference(_lastFix!.timestamp).inMilliseconds / 1000.0;
      if (dt > 0.2) {
        final meters = Geolocator.distanceBetween(_lastFix!.latitude,
            _lastFix!.longitude, pos.latitude, pos.longitude);
        speed = meters / dt;
      }
    }
    _lastFix = pos;
    _derivedSpeedMps = speed;
    final now = pos.timestamp;

    if (!recording && speed > _startSpeedMps) {
      recording = true;
      _tripStart = now;
      _points.clear();
      _hardBrakes = 0;
      _prevSpeed = null;
    }

    if (recording) {
      _points.add(pos);
      if (speed > _startSpeedMps) _lastMoving = now;

      // crude hard-brake detection: decel > 3.5 m/s^2 between fixes
      if (_prevSpeed != null && _prevTs != null) {
        final dt = now.difference(_prevTs!).inMilliseconds / 1000.0;
        if (dt > 0 && (_prevSpeed! - speed) / dt > 3.5) _hardBrakes++;
      }
      _prevSpeed = speed;
      _prevTs = now;

      if (_lastMoving != null && now.difference(_lastMoving!) > _stopAfter) {
        _finishTrip(now);
      }
      notifyListeners();
    }
  }

  /// Manual stop for the demo (don't wait 45s on stage).
  void stopAndSave() {
    if (recording && _points.length > 5) {
      _finishTrip(_points.last.timestamp);
    }
  }

  void _finishTrip(DateTime end) {
    recording = false;
    final start = _tripStart ?? end;
    final durationMin = max(0.5, end.difference(start).inSeconds / 60.0);
    final distMi = liveDistanceMi;
    final avgMph = distMi / (durationMin / 60);
    // Simulated OBD-derived economy: plausible MPG from speed profile
    final mpg = (22 + avgMph * 0.18 + _rng.nextDouble() * 2).clamp(15.0, 38.0);
    final fuelGal = distMi / mpg;

    final trip = Trip(
      id: store.nextId,
      startTime: start,
      endTime: end,
      origin: 'Live start',
      destination: 'Live end',
      routeName: 'Live recorded',
      tag: 'live',
      distanceMi: double.parse(distMi.toStringAsFixed(2)),
      durationMin: double.parse(durationMin.toStringAsFixed(1)),
      avgSpeedMph: double.parse(avgMph.toStringAsFixed(1)),
      maxSpeedMph: double.parse(
          (_points.map((p) => p.speed).fold(0.0, max) * 2.23694)
              .toStringAsFixed(1)),
      mpg: double.parse(mpg.toStringAsFixed(1)),
      fuelGal: double.parse(fuelGal.toStringAsFixed(3)),
      fuelCostUsd:
          double.parse((fuelGal * store.fuelPrice).toStringAsFixed(2)),
      idleMin: 0.4,
      hardBrakingEvents: _hardBrakes.round(),
      obd: Obd(
        avgRpm: 1750 + _rng.nextInt(400),
        coolantWarmupS: 140 + _rng.nextInt(30),
        batteryV: 14.1,
        longTermFuelTrimPct: 7.5,
        avgThrottlePct: 18.5,
      ),
      polyline: livePolyline,
      live: true,
    );
    store.addLiveTrip(trip);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
