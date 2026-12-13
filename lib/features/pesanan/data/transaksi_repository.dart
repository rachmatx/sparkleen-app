import '../../../core/api/api_client.dart';
import '../../../core/delivery/delivery_fee.dart';
import '../../nota/data/nota_data.dart';
import 'transaksi_detail.dart';
import 'transaksi_ringkas.dart';

class TransaksiListResult {
  const TransaksiListResult({
    required this.items,
    required this.page,
    required this.lastPage,
    required this.total,
  });

  final List<TransaksiRingkas> items;
  final int page;
  final int lastPage;
  final int total;
}

class TransaksiRepository {
  TransaksiRepository(this._client);

  final ApiClient _client;

  Future<TransaksiListResult> list({
    required String status,
    int page = 1,
    int perPage = 20,
  }) async {
    final response = await _client.get(
      '/transaksi',
      queryParameters: {'status': status, 'page': page, 'per_page': perPage},
    );

    final items = response.asList
        .whereType<Map>()
        .map(
          (json) => TransaksiRingkas.fromJson(Map<String, dynamic>.from(json)),
        )
        .toList();

    final meta = response.meta;
    return TransaksiListResult(
      items: items,
      page: (meta['page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
    );
  }

  Future<TransaksiDetail> detail(int id) async {
    final response = await _client.get('/transaksi/$id');
    return TransaksiDetail.fromJson(response.asMap);
  }

  /// Asks the outlet to deliver a walk-in order ("Antar saja"). The server
  /// recomputes distance and fee from the outlet and address pins; the values
  /// sent here are the app's estimate, for logging and comparison.
  Future<void> requestDelivery(
    int id, {
    required int addressId,
    DeliveryFee? fee,
  }) async {
    await _client.post(
      '/transaksi/$id/antar',
      body: {
        'id_alamat': addressId,
        'jenis_antar': DeliveryMode.delivery.apiValue,
        'jarak_km': ?fee == null
            ? null
            : (fee.distanceKm * 100).roundToDouble() / 100,
        'ongkir': ?fee?.amount,
      },
    );
  }

  Future<NotaData> nota(int id) async {
    final response = await _client.get('/transaksi/$id/nota');
    return NotaData.fromJson(response.asMap);
  }
}
