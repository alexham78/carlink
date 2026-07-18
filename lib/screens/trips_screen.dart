import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/trip_store.dart';
import '../theme/app_tokens.dart';
import '../util/ui_util.dart';
import '../widgets/section_card.dart';
import '../widgets/stat_tile.dart';
import 'trip_detail_screen.dart';

class TripsScreen extends StatefulWidget {
  final TripStore store;
  const TripsScreen({super.key, required this.store});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  String _filter = 'All';

  static const _filters = ['All', 'Commute', 'Errands', 'Costco', 'Live'];

  bool _matches(Trip t) {
    switch (_filter) {
      case 'Commute':
        return t.tag == 'commute_am' || t.tag == 'commute_pm';
      case 'Errands':
        return t.tag == 'errand';
      case 'Costco':
        return t.tag == 'costco';
      case 'Live':
        return t.live || t.tag == 'live';
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final all = widget.store.trips.reversed.toList(); // newest first
        final filtered = all.where(_matches).toList();
        final now = DateTime.now();
        final month = widget.store.trips
            .where((t) =>
                t.startTime.month == now.month && t.startTime.year == now.year)
            .toList();
        final cutoff = now.subtract(const Duration(days: 7));
        final thisWeek =
            filtered.where((t) => t.startTime.isAfter(cutoff)).toList();
        final earlier =
            filtered.where((t) => !t.startTime.isAfter(cutoff)).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
                child: Row(children: [
                  Text('Trips',
                      style: AppTokens.sora(size: 24, weight: FontWeight.w700)),
                  const Spacer(),
                  const Icon(Icons.search_rounded,
                      color: AppTokens.onSurface),
                  const SizedBox(width: 16),
                  const Icon(Icons.tune_rounded, color: AppTokens.onSurface),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _AllRoutesMap(store: widget.store),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  StatTile(
                      value: '${month.length}',
                      label: 'trips · ${DateFormat('MMM').format(now)}',
                      valueSize: 18),
                  const SizedBox(width: 9),
                  StatTile(
                      value:
                          '${month.fold(0.0, (s, t) => s + t.distanceMi).round()}',
                      label: 'miles',
                      valueSize: 18),
                  const SizedBox(width: 9),
                  StatTile(
                      value:
                          '\$${month.fold(0.0, (s, t) => s + t.fuelCostUsd).round()}',
                      label: 'fuel',
                      valueSize: 18),
                ]),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    for (final f in _filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterChip(
                          label: f,
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (thisWeek.isNotEmpty) ...[
                _groupLabel('This week'),
                ...thisWeek.map((t) => _TripRow(trip: t)),
              ],
              if (earlier.isNotEmpty) ...[
                _groupLabel('Earlier'),
                ...earlier.map((t) => _TripRow(trip: t)),
              ],
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Text('No trips in this filter.',
                        style: AppTokens.manrope(
                            color: AppTokens.onSurfaceVariant)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _groupLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
        child: SectionLabel(text),
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.rChip),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTokens.secondaryContainer : null,
          border:
              selected ? null : Border.all(color: AppTokens.outline),
          borderRadius: BorderRadius.circular(AppTokens.rChip),
        ),
        child: Text(label,
            style: AppTokens.manrope(
                size: 12,
                weight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? AppTokens.onSecondaryContainer
                    : AppTokens.onSurface)),
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  final Trip trip;
  const _TripRow({required this.trip});
  @override
  Widget build(BuildContext context) {
    final f = DateFormat('EEE H:mm');
    return InkWell(
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => TripDetailScreen(trip: trip))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: AppTokens.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14)),
            child: Icon(
                trip.live
                    ? Icons.fiber_manual_record_rounded
                    : destinationIcon(trip.destination),
                color: trip.live ? AppTokens.positive : AppTokens.primary,
                size: 21),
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

class _AllRoutesMap extends StatelessWidget {
  final TripStore store;
  const _AllRoutesMap({required this.store});

  @override
  Widget build(BuildContext context) {
    final trips = store.trips.where((t) => t.polyline.isNotEmpty).toList();
    final allPoints = [for (final t in trips) ...t.polyline];
    final mostRecent = trips.isEmpty ? null : trips.last;

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: 196,
        child: Stack(children: [
          Positioned.fill(
            child: Container(
              color: AppTokens.surfaceContainer,
              child: allPoints.isEmpty
                  ? null
                  : FlutterMap(
                      options: MapOptions(
                        initialCameraFit: CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(allPoints),
                          padding: const EdgeInsets.all(28),
                        ),
                        interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.pinchZoom |
                                InteractiveFlag.drag),
                      ),
                      children: [
                        TileLayer(
                          // Carto Dark Matter: real dark cartography (subtle
                          // color) instead of luminance-inverted OSM grey.
                          urlTemplate:
                              'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                          userAgentPackageName: 'dev.odyssey.app',
                        ),
                        PolylineLayer(
                          polylines: [
                            for (final t in trips)
                              if (t != mostRecent)
                                Polyline(
                                    points: t.polyline,
                                    strokeWidth: 2.5,
                                    color: AppTokens.outline
                                        .withValues(alpha: .5)),
                            if (mostRecent != null)
                              Polyline(
                                  points: mostRecent.polyline,
                                  strokeWidth: 4,
                                  color: AppTokens.primary),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                  color: AppTokens.surface,
                  borderRadius: BorderRadius.circular(16)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_rounded,
                    size: 15, color: AppTokens.primary),
                const SizedBox(width: 6),
                Text('${trips.length} routes · all on-device',
                    style: AppTokens.manrope(
                        size: 10,
                        weight: FontWeight.w600,
                        color: AppTokens.onSurfaceVariant)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
