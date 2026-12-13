import '../../../core/delivery/delivery_fee.dart';
import '../../../core/map/geo_point.dart';

class OutletInfo {
  const OutletInfo({
    required this.nama,
    required this.noWa,
    required this.alamat,
    this.jamBuka = '',
    this.jamTutup = '',
    this.latitude,
    this.longitude,
    this.branches = const [],
  });

  final String nama;
  final String noWa;
  final String alamat;
  final String jamBuka;
  final String jamTutup;
  final double? latitude;
  final double? longitude;

  /// Active outlets (main outlet included) from `cabang` in GET /outlet.
  /// Empty on backends without branch support.
  final List<OutletInfo> branches;

  bool get hasCoordinates => latitude != null && longitude != null;

  GeoPoint? get point =>
      hasCoordinates ? GeoPoint(latitude!, longitude!) : null;

  /// Point of the branch nearest to [customer], which is the branch the
  /// backend assigns a pickup to (falls back to this outlet).
  GeoPoint? nearestPoint(GeoPoint? customer) {
    if (customer == null) return point;
    GeoPoint? best;
    var bestKm = double.infinity;
    for (final branch in branches) {
      final p = branch.point;
      if (p == null) continue;
      final km = DeliveryFee.straightLineKm(p, customer);
      if (km < bestKm) {
        best = p;
        bestKm = km;
      }
    }
    return best ?? point;
  }

  factory OutletInfo.fromJson(Map<String, dynamic> json) {
    final lat = _coordinate(json['latitude'], 90);
    final lng = _coordinate(json['longitude'], 180);
    final valid = lat != null && lng != null && !(lat == 0 && lng == 0);
    return OutletInfo(
      nama: json['nama'] as String? ?? '',
      noWa: json['no_wa'] as String? ?? '',
      alamat: json['alamat'] as String? ?? '',
      jamBuka: json['jam_buka'] as String? ?? '',
      jamTutup: json['jam_tutup'] as String? ?? '',
      latitude: valid ? lat : null,
      longitude: valid ? lng : null,
      branches: [
        for (final branch in json['cabang'] as List? ?? const [])
          if (branch is Map<String, dynamic>) OutletInfo.fromJson(branch),
      ],
    );
  }

  static double? _coordinate(Object? raw, double limit) {
    final value = switch (raw) {
      num n => n.toDouble(),
      String s => double.tryParse(s.trim()),
      _ => null,
    };
    if (value == null || !value.isFinite || value.abs() > limit) return null;
    return value;
  }
}
