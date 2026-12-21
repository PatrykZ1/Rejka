import 'package:boundingbox/widgets/media_location_picker.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class LocationFilter extends StatelessWidget {
  final LatLng? point;
  final double radiusKm;
  final ValueChanged<LatLng?> onPointChanged;
  final ValueChanged<double> onRadiusChanged;

  static const int minRadiusKm = 1;
  static const int maxRadiusKm = 20;

  const LocationFilter({
    super.key,
    required this.point,
    required this.radiusKm,
    required this.onPointChanged,
    required this.onRadiusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final radius = radiusKm.clamp(1.0, 100.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: MediaLocationPicker(
            location: point,
            onLocationSelected: onPointChanged,
          ),
        ),
        const SizedBox(height: 8),
        Text('Promień: ${radius.round()} km'),
        Slider(
          value: radius,
          min: minRadiusKm.toDouble(),
          max: maxRadiusKm.toDouble(),
          divisions: maxRadiusKm - minRadiusKm,
          onChanged: onRadiusChanged,
        ),
        TextButton(
          onPressed: () => onPointChanged(null),
          child: const Text('Wyczyść lokalizację'),
        ),
      ],
    );
  }
}
