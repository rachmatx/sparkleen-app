import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/map/device_location.dart';
import '../../../core/map/geo_point.dart';
import '../../../core/map/map_tiles.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/app_card.dart';

/// Full-screen map with a fixed centre pin. The customer drags the map until
/// the pin sits on their door, then confirms. Pops with a [GeoPoint].
class LocationPickerPage extends ConsumerStatefulWidget {
  const LocationPickerPage({super.key, this.initial});
  final GeoPoint? initial;
  @override
  ConsumerState<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends ConsumerState<LocationPickerPage> {
  final _map = MapController();
  late LatLng _center = widget.initial?.latLng ?? mapDefaultCenter;
  bool _locating = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // Without a saved pin, start from the phone's position when possible.
    if (widget.initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final p = await ref.read(deviceLocatorProvider).current();
      if (!mounted) return;
      setState(() => _center = p.latLng);
      if (_ready) _map.move(p.latLng, 18);
    } on LocationUnavailable catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          action: e.openSettings
              ? SnackBarAction(
                  label: 'Pengaturan',
                  onPressed: () =>
                      ref.read(deviceLocatorProvider).openSettings(),
                )
              : null,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lokasi belum terbaca. Geser peta secara manual.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final point = GeoPoint(_center.latitude, _center.longitude);
    return AppBackdrop(
      child: Scaffold(
        appBar: AppBar(title: const Text('Tandai lokasi')),
        body: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                key: const Key('location-picker-map'),
                mapController: _map,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: widget.initial == null ? 15 : 18,
                  minZoom: 4,
                  maxZoom: 19,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onMapReady: () {
                    _ready = true;
                    _map.move(_center, _map.camera.zoom);
                  },
                  onPositionChanged: (camera, _) =>
                      setState(() => _center = camera.center),
                ),
                children: const [AppMapTiles()],
              ),
            ),
            // Pin tip sits exactly on the map centre.
            const IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: AppMapPin(),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 12,
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  'Geser peta sampai pin tepat di depan rumah atau pintu masukmu.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: FloatingActionButton.extended(
                        key: const Key('locate-me'),
                        heroTag: null,
                        onPressed: _locating ? null : _locate,
                        icon: _locating
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(AppIcons.crosshair),
                        label: Text(_locating ? 'Mencari…' : 'Lokasi saya'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                AppIcons.location_on_outlined,
                                color: theme.colorScheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Titik penjemputan',
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      point.coordinates,
                                      key: const Key('picker-coordinates'),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            key: const Key('confirm-location'),
                            onPressed: () => Navigator.pop(context, point),
                            child: const Text('Pakai titik ini'),
                          ),
                          const SizedBox(height: 8),
                          const AppMapAttribution(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
