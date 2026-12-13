import 'package:latlong2/latlong.dart';

import '../map/geo_point.dart';
import '../utils/formatters.dart';

/// Which legs of the trip the outlet's courier makes.
///
/// Rates are per kilometre of straight-line distance from the outlet to the
/// customer's pin. The backend computes the binding fee; the app shows the
/// same formula as an estimate.
enum DeliveryMode {
  pickup('jemput', 'Jemput saja', 2000),
  pickupAndDelivery('jemput_antar', 'Jemput + antar', 3000),
  delivery('antar', 'Antar saja', 2000);

  const DeliveryMode(this.apiValue, this.label, this.ratePerKm);

  /// Value sent to and read from the API (`jenis_antar`).
  final String apiValue;
  final String label;
  final int ratePerKm;

  static DeliveryMode? fromApi(Object? value) {
    for (final mode in values) {
      if (mode.apiValue == value) return mode;
    }
    return null;
  }
}

/// A fee estimate for one [DeliveryMode] over a known distance.
class DeliveryFee {
  const DeliveryFee({
    required this.mode,
    required this.distanceKm,
    required this.billedKm,
    required this.amount,
  });

  final DeliveryMode mode;

  /// Straight-line distance, unrounded.
  final double distanceKm;

  /// Distance rounded down to whole kilometres, at least 1.
  final int billedKm;
  final int amount;

  /// Returns null when either location is unknown, so the UI can say the
  /// outlet will calculate the fee instead of showing a wrong number.
  static DeliveryFee? estimate({
    required DeliveryMode mode,
    required GeoPoint? outlet,
    required GeoPoint? customer,
  }) {
    if (outlet == null || customer == null) return null;
    return forDistance(
      mode: mode,
      distanceKm: straightLineKm(outlet, customer),
    );
  }

  static DeliveryFee forDistance({
    required DeliveryMode mode,
    required double distanceKm,
  }) {
    final billed = billedKilometres(distanceKm);
    return DeliveryFee(
      mode: mode,
      distanceKm: distanceKm,
      billedKm: billed,
      amount: billed * mode.ratePerKm,
    );
  }

  /// Whole kilometres, rounded down so the customer is never charged for a
  /// partial kilometre, with a 1 km minimum. Float noise (e.g. 2.9999999999)
  /// still counts as the full kilometre.
  static int billedKilometres(double distanceKm) {
    if (!distanceKm.isFinite || distanceKm <= 0) return 1;
    final km = (distanceKm + 1e-6).floor();
    return km < 1 ? 1 : km;
  }

  static double straightLineKm(GeoPoint a, GeoPoint b) =>
      const Distance().as(LengthUnit.Meter, a.latLng, b.latLng) / 1000;
}

/// "3,4 km", one decimal, Indonesian separator.
String formatJarak(double km) =>
    '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

/// Short line for the cashier, prepended to the pickup note until the backend
/// stores `jenis_antar` itself. Kept under [deliveryNoteTagMaxLength].
String deliveryNoteTag(DeliveryMode mode, DeliveryFee? fee) {
  if (fee == null) return '[${mode.label} · ongkir dihitung outlet]';
  return '[${mode.label} · ${fee.billedKm} km · '
      'ongkir ${formatRupiah(fee.amount)}]';
}

/// Room reserved in the 255-character note for [deliveryNoteTag] plus a space.
const deliveryNoteTagMaxLength = 50;
