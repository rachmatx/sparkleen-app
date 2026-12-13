class OutletInfo {
  const OutletInfo({
    required this.nama,
    required this.noWa,
    required this.alamat,
    this.jamBuka = '',
    this.jamTutup = '',
    this.latitude,
    this.longitude,
  });

  final String nama;
  final String noWa;
  final String alamat;
  final String jamBuka;
  final String jamTutup;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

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
