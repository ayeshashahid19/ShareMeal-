import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../services/location_service.dart';
import '../../widgets/common.dart';
import '../../widgets/map_widgets.dart';

/// Lets the user tap a point on the map. Works without location permission.
Future<LatLng?> pickLocation(BuildContext context, LatLng? initial) =>
    Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => MapPickerScreen(initial: initial)),
    );

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.initial});
  final LatLng? initial;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final _map = MapController();
  late LatLng? _point = widget.initial;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _useCurrent() async {
    final here = await context.read<LocationService>().current();
    if (!mounted) return;
    setState(() => _point = here);
    _map.move(here, 16);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose location')),
    body: Column(
      children: [
        Expanded(
          child: AppMap(
            controller: _map,
            center: widget.initial ?? defaultCenter,
            zoom: widget.initial == null ? 11 : 15,
            pins: [
              if (_point != null)
                MapPin(_point!, Icons.place, label: 'Chosen point'),
            ],
            onTap: (p) => setState(() => _point = p),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _point == null
                      ? 'Tap the map to place the pin.'
                      : 'Tap again to move the pin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                AsyncButton(
                  label: 'Use my current location',
                  icon: Icons.my_location,
                  kind: ButtonKind.outlined,
                  onPressed: _useCurrent,
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _point == null
                      ? null
                      : () => Navigator.pop(context, _point),
                  child: const Text('Save this location'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Form row showing whether a map point has been chosen.
class LocationField extends StatelessWidget {
  const LocationField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });
  final LatLng? value;
  final ValueChanged<LatLng> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () async {
      final p = await pickLocation(context, value);
      if (p != null) onChanged(p);
    },
    child: InfoRow(
      value == null ? Icons.add_location_alt_outlined : Icons.place,
      label,
      value == null
          ? 'Tap to choose on the map'
          : 'Location set. Tap to change',
    ),
  );
}
