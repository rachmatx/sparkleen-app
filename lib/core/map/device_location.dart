import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'geo_point.dart';

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message, {this.openSettings = false});
  final String message;
  final bool openSettings;
  @override
  String toString() => message;
}

/// Reads the phone's GPS. Overridden in tests.
class DeviceLocator {
  const DeviceLocator();

  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable(
        'Aktifkan lokasi (GPS) di ponsel, lalu coba lagi.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable(
        'Izin lokasi ditolak. Buka pengaturan aplikasi untuk mengizinkan.',
        openSettings: true,
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationUnavailable(
        'Izin lokasi belum diberikan. Geser peta secara manual.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return GeoPoint(p.latitude, p.longitude);
  }

  Future<void> openSettings() => Geolocator.openAppSettings();
}

final deviceLocatorProvider = Provider<DeviceLocator>(
  (ref) => const DeviceLocator(),
);
