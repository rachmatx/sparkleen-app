import 'package:latlong2/latlong.dart';

/// A pinned location (WGS84) that couriers can open in any maps app.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude, longitude;

  static GeoPoint? tryParse(Object? lat, Object? lng) {
    final la = lat is num ? lat.toDouble() : double.tryParse('${lat ?? ''}');
    final lo = lng is num ? lng.toDouble() : double.tryParse('${lng ?? ''}');
    if (la == null || lo == null) return null;
    if (la < -90 || la > 90 || lo < -180 || lo > 180) return null;
    return GeoPoint(la, lo);
  }

  LatLng get latLng => LatLng(latitude, longitude);

  /// Six decimals is ~11 cm: precise enough for a doorstep, short enough to
  /// fit in the 255-character landmark field.
  String get coordinates =>
      '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';

  String get mapsUrl => 'https://maps.google.com/?q=$coordinates';

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.coordinates == coordinates;

  @override
  int get hashCode => coordinates.hashCode;

  @override
  String toString() => 'GeoPoint($coordinates)';
}
