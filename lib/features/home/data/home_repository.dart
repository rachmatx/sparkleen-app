import '../../../core/api/api_client.dart';
import '../../pesanan/data/transaksi_ringkas.dart';
import 'layanan.dart';
import 'outlet_info.dart';
import 'status_beranda.dart';
import '../../jemput/data/pickup_repository.dart';

class HomeRepository {
  HomeRepository(this._client);

  final ApiClient _client;

  Future<List<Layanan>> layanan() async {
    final response = await _client.get('/layanan');
    return response.asList
        .whereType<Map>()
        .map((item) => Layanan.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<OutletInfo> outlet() async {
    final response = await _client.get('/outlet');
    return OutletInfo.fromJson(response.asMap);
  }

  /// `status=aktif` hanya memuat menunggu/proses/setrika. Cucian siap diambil
  /// (`selesai`) ada di `status=selesai` bersama yang sudah diambil, jadi
  /// disaring di sini. Satu pelanggan hanya boleh punya satu permintaan jemput
  /// aktif dan daftar permintaan diurutkan terbaru dulu, sehingga halaman
  /// pertama sudah cukup.
  Future<StatusBeranda> statusBeranda() async {
    final results = await Future.wait([
      _transaksi('aktif', perPage: 50),
      _transaksi('selesai', perPage: 20),
      _client.get('/permintaan', queryParameters: {'page': 1, 'per_page': 20}),
    ]);
    final aktif = results[0] as List<TransaksiRingkas>;
    final selesai = results[1] as List<TransaksiRingkas>;
    final permintaan = (results[2] as ApiResponse).asList
        .whereType<Map>()
        .map((item) => PickupRequest.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.isActive);
    return StatusBeranda(
      penjemputan: permintaan.isEmpty ? null : permintaan.first,
      siapDiambil: selesai.where((item) => item.isSiapDiambil).toList(),
      aktif: aktif.where((item) => item.isAktif).toList(),
    );
  }

  Future<List<TransaksiRingkas>> _transaksi(
    String status, {
    required int perPage,
  }) async {
    final response = await _client.get(
      '/transaksi',
      queryParameters: {'status': status, 'page': 1, 'per_page': perPage},
    );
    return response.asList
        .whereType<Map>()
        .map(
          (item) => TransaksiRingkas.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }
}
