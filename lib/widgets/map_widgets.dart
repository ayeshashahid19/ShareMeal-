import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

/// Shown first when no position is known.
const defaultCenter = LatLng(31.5204, 74.3587); // Lahore

class MapPin {
  const MapPin(
    this.point,
    this.icon, {
    this.label = '',
    this.color = AppColors.primary,
    this.onTap,
  });
  final LatLng point;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
}

/// OpenStreetMap with markers. No API key is needed.
class AppMap extends StatelessWidget {
  const AppMap({
    super.key,
    required this.pins,
    this.center,
    this.zoom = 13,
    this.interactive = true,
    this.controller,
    this.onTap,
    this.line = const [],
  });

  final List<MapPin> pins;
  final LatLng? center;
  final double zoom;
  final bool interactive;
  final MapController? controller;
  final void Function(LatLng)? onTap;

  /// A straight connecting line. This is not a road route.
  final List<LatLng> line;

  @override
  Widget build(BuildContext context) {
    final points = pins.map((p) => p.point).toSet().toList();
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center ?? points.firstOrNull ?? defaultCenter,
        initialZoom: zoom,
        minZoom: 3,
        maxZoom: 18,
        initialCameraFit: center == null && points.length > 1
            ? CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(48),
                maxZoom: 15,
              )
            : null,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onTap: onTap == null ? null : (_, point) => onTap!(point),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: AppConfig.mapUserAgent,
        ),
        if (line.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: line,
                strokeWidth: 3,
                color: AppColors.primary,
                pattern: const StrokePattern.dotted(),
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            for (final p in pins)
              Marker(
                point: p.point,
                width: 44,
                height: 44,
                child: Semantics(
                  button: p.onTap != null,
                  label: p.label,
                  child: GestureDetector(
                    onTap: p.onTap,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: p.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(blurRadius: 4, color: Colors.black26),
                        ],
                      ),
                      child: Icon(p.icon, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ),
          ],
        ),
        SimpleAttributionLayer(
          builder: (_) => const Text('© OpenStreetMap contributors'),
        ),
      ],
    );
  }
}

/// A small map inside a page. It does not react to touch, so that scrolling
/// the page never moves the map.
class MiniMap extends StatelessWidget {
  const MiniMap({super.key, required this.pins, this.line = const []});
  final List<MapPin> pins;
  final List<LatLng> line;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Gap.radius),
    child: SizedBox(
      height: 190,
      child: AppMap(pins: pins, line: line, zoom: 14, interactive: false),
    ),
  );
}
