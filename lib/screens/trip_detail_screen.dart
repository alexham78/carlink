import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../models/trip.dart';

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
      appBar: AppBar(
          title: Text('${trip.origin} → ${trip.destination}'),
          backgroundColor: const Color(0xFF0B1220)),
      body: Column(children: [
        Expanded(
          flex: 3,
          child: FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: 12.5),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'dev.drivemind.app',
              ),
              PolylineLayer(polylines: [
                Polyline(
                    points: pts,
                    strokeWidth: 4,
                    color: const Color(0xFF34D399)),
              ]),
              MarkerLayer(markers: [
                if (pts.isNotEmpty)
                  Marker(
                      point: pts.first,
                      child: const Icon(Icons.trip_origin,
                          color: Colors.white, size: 20)),
                if (pts.isNotEmpty)
                  Marker(
                      point: pts.last,
                      child: const Icon(Icons.location_on,
                          color: Colors.redAccent, size: 26)),
              ]),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(DateFormat('EEEE, MMM d · h:mm a').format(trip.startTime),
                style: TextStyle(color: Colors.grey[400])),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('${trip.distanceMi} mi'),
              _chip('${trip.durationMin} min'),
              _chip('${trip.avgSpeedMph} mph avg'),
              _chip('${trip.mpg} mpg'),
              _chip('\$${trip.fuelCostUsd} fuel'),
              _chip('${trip.hardBrakingEvents} hard brakes'),
              _chip('${trip.idleMin} min idle'),
            ]),
            const SizedBox(height: 14),
            const Text('OBD-II (simulated)',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            _obdRow('Avg RPM', '${trip.obd.avgRpm}'),
            _obdRow('Coolant warm-up', '${trip.obd.coolantWarmupS}s'),
            _obdRow('Battery', '${trip.obd.batteryV} V'),
            _obdRow('Long-term fuel trim',
                '${trip.obd.longTermFuelTrimPct}%'),
            _obdRow('Avg throttle', '${trip.obd.avgThrottlePct}%'),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(String label) => Chip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        backgroundColor: const Color(0xFF111A2E),
        side: BorderSide.none,
      );

  Widget _obdRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(color: Colors.grey[400]))),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}
