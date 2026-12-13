import '../../../core/map/geo_point.dart';

/// Until the backend stores coordinates, the pin travels inside `patokan`
/// as a Google Maps link. The server already copies `patokan` into every
/// pickup request, so cashiers and couriers can tap it right away.
abstract final class LandmarkLocation {
  static const maxLength = 255;
  static const separator = ' · ';
  static const prefix = 'Peta: ';

  static final _link = RegExp(
    r'(?:^|\s·\s)Peta: https://maps\.google\.com/\?q='
    r'(-?\d{1,2}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)\s*$',
  );

  /// Longest suffix a pin can add, so the form can cap the user's text.
  static const _longestPin =
      '$separator${prefix}https://maps.google.com/?q='
      '-90.000000,-180.000000';

  static int maxTextLength({required bool withPin}) =>
      withPin ? maxLength - _longestPin.length : maxLength;

  static String compose(String text, GeoPoint? point) {
    final clean = text.trim();
    if (point == null) return clean;
    final link = '$prefix${point.mapsUrl}';
    return clean.isEmpty ? link : '$clean$separator$link';
  }

  static ({String text, GeoPoint? point}) split(String raw) {
    final m = _link.firstMatch(raw);
    if (m == null) return (text: raw.trim(), point: null);
    return (
      text: raw.substring(0, m.start).trim(),
      point: GeoPoint.tryParse(m.group(1), m.group(2)),
    );
  }
}
