import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../models/trip.dart';
import '../theme/app_tokens.dart';

class TripDetailScreen extends StatelessWidget {
  final Trip trip;
  const TripDetailScreen({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final pts = trip.polyline;
    final center = pts.isEmpty
        ? const LatLng(33.72, -117.85)
        : LatLng(
            pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length,
            pts.map((p) => p.longitude).reduce((a, b) => a + b) / pts.length,
          );
    return Scaffold(
      backgroundColor: AppTokens.surface,
      appBar: AppBar(
        title: Text('${trip.origin} → ${trip.destination}',
            style: AppTokens.sora(size: 17, weight: FontWeight.w700)),
        backgroundColor: AppTokens.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: Column(children: [
        Expanded(
          flex: 3,
          child: FlutterMap(
            options: MapOptions(
                initialCenter: center,
                initialZoom: 12.5,
                initialCameraFit: pts.isEmpty
                    ? null
                    : CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(pts),
                        padding: const EdgeInsets.all(40))),
            children: [
              TileLayer(
                // Carto Dark Matter: real dark cartography (subtle color)
                // instead of luminance-inverted OSM grey.
                urlTemplate:
                    'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                userAgentPackageName: 'dev.odyssey.app',
              ),
              PolylineLayer(polylines: [
                Polyline(
                    points: pts,
                    strokeWidth: 4,
                    color: AppTokens.primary),
              ]),
              MarkerLayer(markers: [
                if (pts.isNotEmpty)
                  Marker(
                      point: pts.first,
                      child: const Icon(Icons.trip_origin,
                          color: AppTokens.onSurface, size: 20)),
                if (pts.isNotEmpty)
                  Marker(
                      point: pts.last,
                      child: const Icon(Icons.location_on,
                          color: AppTokens.primary, size: 26)),
              ]),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: ListView(padding: const EdgeInsets.all(18), children: [
            Text(DateFormat('EEEE, MMM d · h:mm a').format(trip.startTime),
                style: AppTokens.manrope(
                    size: 13, color: AppTokens.onSurfaceVariant)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('${trip.distanceMi} mi'),
              _chip('${trip.durationMin} min'),
              _chip('${trip.avgSpeedMph} mph avg'),
              _chip('${trip.mpg} mpg'),
              _chip('\$${trip.fuelCostUsd} fuel'),
              _chip('${trip.hardBrakingEvents} hard brakes'),
              _chip('${trip.idleMin} min idle'),
            ]),
            const SizedBox(height: 16),
            Text('OBD-II (simulated)',
                style: AppTokens.sora(size: 14, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            _obdRow('Avg RPM', '${trip.obd.avgRpm}'),
            _obdRow('Coolant warm-up', '${trip.obd.coolantWarmupS}s'),
            _obdRow('Battery', '${trip.obd.batteryV} V'),
            _obdRow('Long-term fuel trim', '${trip.obd.longTermFuelTrimPct}%'),
            _obdRow('Avg throttle', '${trip.obd.avgThrottlePct}%'),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: AppTokens.surfaceContainer,
            borderRadius: BorderRadius.circular(AppTokens.rChip)),
        child: Text(label,
            style: AppTokens.manrope(size: 12, weight: FontWeight.w600)),
      );

  Widget _obdRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(k,
                  style: AppTokens.manrope(
                      size: 13, color: AppTokens.onSurfaceVariant))),
          Text(v,
              style: AppTokens.manrope(size: 13, weight: FontWeight.w700)),
        ]),
      );
}
