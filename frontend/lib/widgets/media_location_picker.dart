import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class MediaLocationPicker extends StatefulWidget {
  const MediaLocationPicker({
    super.key,
    required this.location,
    this.onLocationSelected,
  });

  final LatLng? location;
  final ValueChanged<LatLng>? onLocationSelected;

  @override
  State<MediaLocationPicker> createState() => _MediaLocationPickerState();
}

class _MediaLocationPickerState extends State<MediaLocationPicker> {
  static const _polandCenter = LatLng(52.1, 19.4);
  static const _osmCopyrightUrl = 'https://www.openstreetmap.org/copyright';

  final _mapController = MapController();
  bool _mapReady = false;
  LatLng? _pendingMapSelection;

  @override
  void didUpdateWidget(covariant MediaLocationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mapSelection = _pendingMapSelection;
    _pendingMapSelection = null;
    if (mapSelection != null && _sameLocation(widget.location, mapSelection)) {
      return;
    }
    if (_mapReady && !_sameLocation(widget.location, oldWidget.location)) {
      final location = widget.location ?? _polandCenter;
      final zoom = widget.location == null ? 5.5 : _mapController.camera.zoom;
      _mapController.move(location, zoom);
    }
  }

  bool _sameLocation(LatLng? first, LatLng? second) =>
      first?.latitude == second?.latitude &&
      first?.longitude == second?.longitude;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _openOsmCopyright() async {
    final opened = await launchUrl(Uri.parse(_osmCopyrightUrl));
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nie udało się otworzyć informacji o licencji OSM.'),
        ),
      );
    }
  }

  void _changeZoom(double delta) {
    final camera = _mapController.camera;
    final zoom = (camera.zoom + delta).clamp(3.0, 18.0).toDouble();
    final selectedPoint = widget.location;
    final focalPoint = selectedPoint == null
        ? camera.nonRotatedSize.center(Offset.zero)
        : camera.latLngToScreenOffset(selectedPoint);
    final center = camera.focusedZoomCenter(focalPoint, zoom);
    _mapController.move(center, zoom);
  }

  void _onMapTap(LatLng point) {
    final onLocationSelected = widget.onLocationSelected;
    if (onLocationSelected == null) return;
    _pendingMapSelection = point;
    onLocationSelected(point);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = widget.location;
    final canSelectLocation = widget.onLocationSelected != null;
    final selectedPoint = location == null
        ? null
        : LatLng(location.latitude, location.longitude);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Icon(Icons.place_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Lokalizacja',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 236,
            child: Stack(
              children: [
                FlutterMap(
                  key: const Key('media-location-map'),
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: selectedPoint ?? _polandCenter,
                    initialZoom: selectedPoint == null ? 5.5 : 12,
                    minZoom: 3,
                    maxZoom: 18,
                    interactionOptions: const InteractionOptions(
                      flags:
                          InteractiveFlag.drag |
                          InteractiveFlag.flingAnimation |
                          InteractiveFlag.pinchMove |
                          InteractiveFlag.pinchZoom |
                          InteractiveFlag.scrollWheelZoom,
                    ),
                    onMapReady: () => _mapReady = true,
                    onTap: canSelectLocation
                        ? (_, point) => _onMapTap(point)
                        : null,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'Rejka/com.example.boundingbox',
                    ),
                    if (selectedPoint != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: selectedPoint,
                            width: 48,
                            height: 48,
                            alignment: Alignment.topCenter,
                            child: Icon(
                              Icons.location_pin,
                              key: const Key('media-location-marker'),
                              size: 48,
                              color: theme.colorScheme.primary,
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: _openOsmCopyright,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Text(
                          '© OpenStreetMap contributors · ODbL 1.0',
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Column(
                    children: [
                      _MapControl(
                        icon: Icons.add,
                        tooltip: 'Przybliż mapę',
                        onPressed: () => _changeZoom(1),
                      ),
                      const SizedBox(height: 6),
                      _MapControl(
                        icon: Icons.remove,
                        tooltip: 'Oddal mapę',
                        onPressed: () => _changeZoom(-1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  !canSelectLocation
                      ? Icons.place_outlined
                      : location == null
                      ? Icons.touch_app_outlined
                      : Icons.check,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    !canSelectLocation
                        ? 'Lokalizacja przypisana do tego medium.'
                        : location == null
                        ? 'Dotknij mapy, aby postawić pinezkę. Możesz przesuwać i przybliżać mapę.'
                        : 'Pinezka ustawiona. Współrzędne możesz doprecyzować poniżej.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: const CircleBorder(),
    elevation: 3,
    child: IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon),
    ),
  );
}
