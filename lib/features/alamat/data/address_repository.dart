import '../../../core/api/api_client.dart';
import '../../../core/map/geo_point.dart';
import 'landmark_location.dart';

class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.label,
    required this.address,
    this.landmark = '',
    this.isDefault = false,
    this.point,
  });
  final int id;
  final String label, address;

  /// The customer's own landmark text, without the map link.
  final String landmark;
  final bool isDefault;

  /// Pinned map location, if the customer marked one.
  final GeoPoint? point;

  factory CustomerAddress.fromJson(Map<String, dynamic> json) {
    final landmark = LandmarkLocation.split(json['patokan'] as String? ?? '');
    return CustomerAddress(
      id: (json['id_alamat'] as num).toInt(),
      label: json['label'] as String,
      address: json['alamat'] as String,
      landmark: landmark.text,
      isDefault: json['is_default'] == true,
      // Prefer real columns once the backend has them; fall back to the link.
      point:
          GeoPoint.tryParse(json['latitude'], json['longitude']) ??
          landmark.point,
    );
  }
}

class AddressList {
  const AddressList({required this.items, this.page = 1, this.lastPage = 1});
  final List<CustomerAddress> items;
  final int page, lastPage;
}

class AddressRepository {
  AddressRepository(this.client);
  final ApiClient client;
  Future<AddressList> list({int page = 1}) async {
    final r = await client.get(
      '/alamat',
      queryParameters: {'page': page, 'per_page': 20},
    );
    return AddressList(
      items: r.asList
          .whereType<Map>()
          .map((v) => CustomerAddress.fromJson(Map<String, dynamic>.from(v)))
          .toList(),
      page: (r.meta['page'] as num?)?.toInt() ?? page,
      lastPage: (r.meta['last_page'] as num?)?.toInt() ?? 1,
    );
  }

  Future<void> save({
    int? id,
    required String label,
    required String address,
    required String landmark,
    required bool isDefault,
    GeoPoint? point,
  }) async {
    final body = {
      'label': label,
      'alamat': address,
      'patokan': LandmarkLocation.compose(landmark, point),
      'is_default': isDefault,
      // Ignored by the current backend; stored once it adds the columns.
      'latitude': point?.latitude,
      'longitude': point?.longitude,
    };
    if (id == null) {
      await client.post('/alamat', body: body);
    } else {
      await client.patch('/alamat/$id', body: body);
    }
  }

  Future<CustomerAddress> get(int id) async =>
      CustomerAddress.fromJson((await client.get('/alamat/$id')).asMap);
  Future<void> primary(int id) async {
    await client.post('/alamat/$id/utama');
  }

  Future<void> delete(int id) async {
    await client.delete('/alamat/$id');
  }
}
