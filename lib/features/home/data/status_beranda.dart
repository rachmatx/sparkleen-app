import '../../jemput/data/pickup_repository.dart';
import '../../pesanan/data/transaksi_ringkas.dart';

/// Ringkasan semua hal yang sedang berjalan untuk pelanggan: permintaan
/// jemput yang belum menjadi transaksi, cucian yang siap diambil, dan pesanan
/// yang masih diproses.
class StatusBeranda {
  const StatusBeranda({
    this.penjemputan,
    this.siapDiambil = const [],
    this.aktif = const [],
  });

  final PickupRequest? penjemputan;
  final List<TransaksiRingkas> siapDiambil;
  final List<TransaksiRingkas> aktif;

  /// Siap diambil lebih dulu karena butuh tindakan pelanggan.
  List<TransaksiRingkas> get pesanan => [...siapDiambil, ...aktif];

  bool get isEmpty => penjemputan == null && pesanan.isEmpty;
}
