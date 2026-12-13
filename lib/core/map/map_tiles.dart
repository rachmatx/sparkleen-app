import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_icons.dart';

/// Tile server, overridable at build time:
/// `--dart-define=MAP_TILE_URL=https://tiles.example.com/{z}/{x}/{y}.png`.
const mapTileUrl = String.fromEnvironment(
  'MAP_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

/// Where the picker opens when the address has no pin and GPS is unavailable.
/// Override with `--dart-define=MAP_DEFAULT_CENTER=-6.200000,106.816666`.
const _defaultCenter = String.fromEnvironment(
  'MAP_DEFAULT_CENTER',
  defaultValue: '-6.175392,106.827153',
);

LatLng get mapDefaultCenter {
  final parts = _defaultCenter.split(',');
  final lat = parts.isNotEmpty ? double.tryParse(parts[0].trim()) : null;
  final lng = parts.length > 1 ? double.tryParse(parts[1].trim()) : null;
  return lat != null && lng != null
      ? LatLng(lat, lng)
      : const LatLng(-6.175392, 106.827153);
}

/// Tests and screenshot captures turn tiles off so nothing hits the network.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

class AppMapTiles extends ConsumerWidget {
  const AppMapTiles({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mapTilesEnabledProvider)) {
      return const _OfflineMapBackground();
    }
    return TileLayer(
      urlTemplate: mapTileUrl,
      userAgentPackageName: 'com.sparkleen.sparkleen_mobile',
      maxNativeZoom: 19,
    );
  }
}

/// OpenStreetMap requires visible credit wherever its tiles are shown.
class AppMapAttribution extends StatelessWidget {
  const AppMapAttribution({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Peta © OpenStreetMap contributors',
      textAlign: TextAlign.center,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Neutral street-grid backdrop used when tiles are disabled.
class _OfflineMapBackground extends StatelessWidget {
  const _OfflineMapBackground();
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _GridPainter(
        background: dark ? const Color(0xFF1E2630) : const Color(0xFFEDEFE9),
        road: dark ? const Color(0xFF34404D) : Colors.white,
      ),
      size: Size.infinite,
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.background, required this.road});
  final Color background, road;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final minor = Paint()
      ..color = road
      ..strokeWidth = 6;
    final major = Paint()
      ..color = road
      ..strokeWidth = 12;
    for (var x = -40.0; x < size.width; x += 90) {
      canvas.drawLine(Offset(x, 0), Offset(x + 30, size.height), minor);
    }
    for (var y = 30.0; y < size.height; y += 110) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 20), minor);
    }
    canvas.drawLine(
      Offset(0, size.height * .62),
      Offset(size.width, size.height * .48),
      major,
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.background != background || old.road != road;
}

/// The pin drawn on maps: its tip marks the exact spot.
class AppMapPin extends StatelessWidget {
  const AppMapPin({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Icon(
      AppIcons.map_pin_fill,
      size: size,
      color: colors.primary,
      shadows: const [Shadow(blurRadius: 6, color: Color(0x55000000))],
    );
  }
}
