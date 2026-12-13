import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../data/outlet_info.dart';

/// Tile server for the outlet map. Override at build time with
/// `--dart-define=MAP_TILE_URL=https://.../{z}/{x}/{y}.png?key=...` to use a
/// commercial provider (MapTiler, Stadia, …) instead of OpenStreetMap.
const mapTileUrl = String.fromEnvironment(
  'MAP_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);
const mapAttribution = String.fromEnvironment(
  'MAP_ATTRIBUTION',
  defaultValue: '© OpenStreetMap',
);

/// Lets tests swap network tiles for a local image.
final mapTileProviderProvider = Provider<TileProvider>(
  (ref) => NetworkTileProvider(silenceExceptions: true),
);

class OutletMapPreview extends ConsumerWidget {
  const OutletMapPreview({
    super.key,
    required this.outlet,
    required this.onOpen,
  });

  final OutletInfo outlet;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final point = LatLng(outlet.latitude!, outlet.longitude!);
    return Semantics(
      button: true,
      label:
          'Peta lokasi ${outlet.nama}. Ketuk untuk membuka di aplikasi peta.',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppColors.radiusInput),
        child: SizedBox(
          height: 150,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: 16,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: mapTileUrl,
                    userAgentPackageName: 'com.sparkleen.sparkleen_mobile',
                    tileProvider: ref.watch(mapTileProviderProvider),
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: Icon(
                          AppIcons.location_on_outlined,
                          size: 44,
                          color: colors.primary,
                          shadows: const [
                            Shadow(color: Colors.white, blurRadius: 6),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onOpen),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    color: Colors.white.withValues(alpha: 0.85),
                    child: const Text(
                      mapAttribution,
                      style: TextStyle(fontSize: 10, color: Colors.black87),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
