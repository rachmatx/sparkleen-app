import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/api/api_exception.dart';
import 'package:sparkleen_mobile/core/delivery/delivery_fee.dart';
import 'package:sparkleen_mobile/core/map/geo_point.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/data/outlet_info.dart';
import 'package:sparkleen_mobile/features/jemput/data/pickup_repository.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';
import 'package:sparkleen_mobile/features/pesanan/data/transaksi_detail.dart';
import 'package:sparkleen_mobile/features/pesanan/presentation/widgets/delivery_card.dart';

import '../support/address_fakes.dart';
import '../support/home_fakes.dart';
import '../support/pesanan_fakes.dart';
import '../support/redesign_fixtures.dart';

const _outlet = OutletInfo(
  nama: 'Sparkleen Laundry',
  noWa: '6281234567890',
  alamat: 'Jl. Contoh No. 1',
  latitude: -6.4025,
  longitude: 106.7942,
);

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  group('DeliveryFee', () {
    test('rates per mode', () {
      expect(DeliveryMode.pickup.ratePerKm, 2000);
      expect(DeliveryMode.delivery.ratePerKm, 2000);
      expect(DeliveryMode.pickupAndDelivery.ratePerKm, 3000);
    });

    test('estimates from the nearest active branch', () {
      final outlet = OutletInfo.fromJson({
        'nama': 'Pusat',
        'latitude': -6.4,
        'longitude': 106.8,
        'cabang': [
          {'nama': 'Pusat', 'latitude': -6.4, 'longitude': 106.8},
          {'nama': 'Utara', 'latitude': -6.36, 'longitude': 106.8},
          {'nama': 'Tanpa titik'},
        ],
      });
      expect(outlet.branches.map((b) => b.nama), [
        'Pusat',
        'Utara',
        'Tanpa titik',
      ]);
      const home = GeoPoint(-6.37, 106.8);
      expect(outlet.nearestPoint(home), const GeoPoint(-6.36, 106.8));
      expect(outlet.nearestPoint(null), const GeoPoint(-6.4, 106.8));
      // Backends without branches keep using the main outlet.
      expect(_outlet.nearestPoint(home), const GeoPoint(-6.4025, 106.7942));
      final fee = DeliveryFee.estimate(
        mode: DeliveryMode.pickup,
        outlet: outlet.nearestPoint(home),
        customer: home,
      )!;
      expect(fee.billedKm, 1);
      expect(fee.amount, 2000);
    });

    test('rounds down to whole km with a 1 km minimum', () {
      expect(DeliveryFee.billedKilometres(0), 1);
      expect(DeliveryFee.billedKilometres(0.4), 1);
      expect(DeliveryFee.billedKilometres(1), 1);
      expect(DeliveryFee.billedKilometres(1.9), 1);
      expect(DeliveryFee.billedKilometres(2.3), 2);
      expect(DeliveryFee.billedKilometres(2.9999999999), 3);
      expect(DeliveryFee.billedKilometres(3.8), 3);
      expect(DeliveryFee.billedKilometres(double.nan), 1);
      final fee = DeliveryFee.forDistance(
        mode: DeliveryMode.pickupAndDelivery,
        distanceKm: 2.3,
      );
      expect(fee.billedKm, 2);
      expect(fee.amount, 6000);
    });

    test('straight-line distance between pins', () {
      // 0,03° of latitude is about 3,32 km.
      final km = DeliveryFee.straightLineKm(
        const GeoPoint(-6.4025, 106.7942),
        const GeoPoint(-6.3725, 106.7942),
      );
      expect(km, closeTo(3.32, 0.02));
    });

    test('unknown pins give no estimate', () {
      expect(
        DeliveryFee.estimate(
          mode: DeliveryMode.pickup,
          outlet: null,
          customer: const GeoPoint(-6.3, 106.8),
        ),
        isNull,
      );
      expect(
        DeliveryFee.estimate(
          mode: DeliveryMode.pickup,
          outlet: const GeoPoint(-6.3, 106.8),
          customer: null,
        ),
        isNull,
      );
    });

    test('note tag fits the space reserved in the note', () {
      final huge = DeliveryFee.forDistance(
        mode: DeliveryMode.pickupAndDelivery,
        distanceKm: 999,
      );
      expect(
        deliveryNoteTag(DeliveryMode.pickupAndDelivery, huge).length + 1,
        lessThanOrEqualTo(deliveryNoteTagMaxLength),
      );
    });
  });

  test('pickup and order parse delivery fields from the API', () {
    final pickup = PickupRequest.fromJson({
      'id_permintaan': 1,
      'status': 'menunggu',
      'berat_perkiraan': 3,
      'estimasi_harga': 21000,
      'alamat_jemput': 'Jl. Melati No. 7',
      'tgl_jemput': '2026-12-14T12:00:00+07:00',
      'slot_jemput': 'siang',
      'jenis_antar': 'jemput_antar',
      'jarak_km': 3.32,
      'ongkir': 12000,
    });
    expect(pickup.deliveryMode, DeliveryMode.pickupAndDelivery);
    expect(pickup.deliveryFee, 12000);

    final legacy = PickupRequest.fromJson({
      'id_permintaan': 1,
      'status': 'menunggu',
      'berat_perkiraan': 3,
      'estimasi_harga': 21000,
      'alamat_jemput': 'Jl. Melati No. 7',
      'tgl_jemput': '2026-12-14T12:00:00+07:00',
      'slot_jemput': 'siang',
    });
    expect(legacy.deliveryMode, DeliveryMode.pickup);
    expect(legacy.deliveryFee, isNull);

    final antar = TransaksiAntar.fromJson({
      'status': 'menunggu',
      'jenis_antar': 'antar',
      'alamat': 'Jl. Melati No. 7',
      'jarak_km': 2.1,
      'ongkir': 6000,
    });
    expect(antar.mode, DeliveryMode.delivery);
    expect(antar.statusLabel, 'Menunggu konfirmasi outlet');
  });

  Future<FakeTransaksiRepository> pumpCard(
    WidgetTester tester, {
    Object? error,
  }) async {
    final transaksi = redesignTransaksiRepository()..deliveryError = error;
    final detail = transaksi.detailResults[87]!;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          addressRepositoryProvider.overrideWithValue(
            FakeAddresses()
              ..items = [
                savedAddress(point: const GeoPoint(-6.3725, 106.7942)),
              ],
          ),
          homeRepositoryProvider.overrideWithValue(
            FakeHomeRepository()..outletResult = _outlet,
          ),
          transaksiRepositoryProvider.overrideWithValue(transaksi),
        ],
        child: MaterialApp(
          theme: buildAppTheme(brightness: Brightness.light),
          home: Scaffold(
            body: DeliveryCard(detail: detail, onChanged: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delivery-request')));
    await tester.pumpAndSettle();
    return transaksi;
  }

  testWidgets('walk-in order can ask for delivery at Rp2.000/km', (
    tester,
  ) async {
    final transaksi = await pumpCard(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('delivery-fee'))).data,
      'Rp 6.000',
    );
    await tester.tap(find.text('Kirim permintaan antar'));
    await tester.pumpAndSettle();
    expect(transaksi.deliveryCalls.single, (id: 87, addressId: 1, fee: 6000));
    expect(find.text('Kirim permintaan antar'), findsNothing);
  });

  testWidgets('missing backend endpoint explains how to get delivery', (
    tester,
  ) async {
    await pumpCard(
      tester,
      error: const ApiException(
        code: 'NOT_FOUND',
        message: 'Not found',
        statusCode: 404,
      ),
    );
    await tester.tap(find.text('Kirim permintaan antar'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Hubungi outlet untuk minta diantar'),
      findsOneWidget,
    );
  });

  testWidgets('delivered order shows its delivery instead of the offer', (
    tester,
  ) async {
    final base = redesignTransaksiRepository().detailResults[87]!;
    final detail = TransaksiDetail(
      id: base.id,
      noNota: base.noNota,
      tglMasuk: base.tglMasuk,
      totalBerat: base.totalBerat,
      totalBiaya: base.totalBiaya,
      diskon: base.diskon,
      grandTotal: base.grandTotal,
      status: base.status,
      statusLabel: base.statusLabel,
      statusPembayaran: base.statusPembayaran,
      items: base.items,
      pembayaran: base.pembayaran,
      timeline: base.timeline,
      antar: const TransaksiAntar(
        status: 'diantar',
        alamat: 'Jl. Melati No. 7',
        jarakKm: 2.1,
        ongkir: 6000,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryCard(detail: detail, onChanged: () {}),
        ),
      ),
    );
    expect(find.text('Sedang diantar'), findsOneWidget);
    expect(find.text('2,1 km · Ongkir Rp 6.000'), findsOneWidget);
    expect(find.byKey(const Key('delivery-request')), findsNothing);
  });
}
