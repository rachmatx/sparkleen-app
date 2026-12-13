import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sparkleen_mobile/core/map/device_location.dart';
import 'package:sparkleen_mobile/core/map/geo_point.dart';
import 'package:sparkleen_mobile/core/map/map_tiles.dart';
import 'package:sparkleen_mobile/core/providers.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/alamat/data/address_repository.dart';
import 'package:sparkleen_mobile/features/alamat/data/landmark_location.dart';
import 'package:sparkleen_mobile/features/alamat/presentation/address_page.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';

import '../support/address_fakes.dart';
import '../support/auth_fakes.dart';

class _SignedIn extends AuthController {
  @override
  Future<AuthState> build() async => const AuthAuthenticated(testPelanggan);
  @override
  Future<void> refreshMe() async {}
}

class _FakeLocator extends DeviceLocator {
  _FakeLocator(this.result);
  final Object result;
  int calls = 0;
  @override
  Future<GeoPoint> current() async {
    calls++;
    if (result is GeoPoint) return result as GeoPoint;
    throw result;
  }
}

const _home = GeoPoint(-6.402484, 106.794243);

Widget _app(
  FakeAddresses repo,
  DeviceLocator locator, {
  Widget page = const AddressPage(),
  Brightness mode = Brightness.light,
}) => ProviderScope(
  overrides: [
    addressRepositoryProvider.overrideWithValue(repo),
    authControllerProvider.overrideWith(_SignedIn.new),
    deviceLocatorProvider.overrideWithValue(locator),
    mapTilesEnabledProvider.overrideWithValue(false),
  ],
  child: MaterialApp(
    theme: buildAppTheme(brightness: mode),
    home: page,
  ),
);

void main() {
  group('LandmarkLocation', () {
    test('compose and split round-trip the pin and the text', () {
      final raw = LandmarkLocation.compose('Pagar biru', _home);
      expect(
        raw,
        'Pagar biru · Peta: https://maps.google.com/?q=-6.402484,106.794243',
      );
      final back = LandmarkLocation.split(raw);
      expect(back.text, 'Pagar biru');
      expect(back.point, _home);
    });

    test('pin without text and text without pin', () {
      final only = LandmarkLocation.compose('', _home);
      expect(only, startsWith('Peta: https://maps.google.com/?q='));
      expect(LandmarkLocation.split(only).text, '');
      expect(LandmarkLocation.split(only).point, _home);
      expect(LandmarkLocation.compose(' Rumah hijau ', null), 'Rumah hijau');
      expect(LandmarkLocation.split('Rumah hijau').point, isNull);
    });

    test('longest text with a pin still fits 255 characters', () {
      final max = LandmarkLocation.maxTextLength(withPin: true);
      final raw = LandmarkLocation.compose(
        'x' * max,
        const GeoPoint(-89.999999, -179.999999),
      );
      expect(raw.length, lessThanOrEqualTo(255));
    });

    test('backend columns win over the link', () {
      final a = CustomerAddress.fromJson({
        'id_alamat': 1,
        'label': 'Rumah',
        'alamat': 'Jl. Melati No. 7',
        'patokan': LandmarkLocation.compose('Pagar biru', _home),
        'latitude': '-6.1',
        'longitude': 106.8,
      });
      expect(a.landmark, 'Pagar biru');
      expect(a.point, const GeoPoint(-6.1, 106.8));
    });
  });

  testWidgets('customer pins a location with GPS and saves it', (tester) async {
    final repo = FakeAddresses();
    final locator = _FakeLocator(_home);
    await tester.pumpWidget(
      _app(repo, locator, page: AddressEditPage(initial: repo.items.first)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Titik lokasi (opsional)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('pick-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick-location')));
    await tester.pumpAndSettle();
    expect(find.text('Tandai lokasi'), findsOneWidget);
    // No saved pin: the picker starts from GPS.
    expect(locator.calls, 1);
    expect(
      tester.widget<Text>(find.byKey(const Key('picker-coordinates'))).data,
      _home.coordinates,
    );
    await tester.tap(find.byKey(const Key('confirm-location')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pinned-coordinates')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Simpan alamat'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan alamat'));
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(repo.lastPoint, _home);
  });

  testWidgets('removing the pin saves without a location', (tester) async {
    final repo = FakeAddresses()..items = [savedAddress(point: _home)];
    await tester.pumpWidget(
      _app(
        repo,
        _FakeLocator(_home),
        page: AddressEditPage(initial: repo.items.first),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('clear-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('clear-location')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-location')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Simpan alamat'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan alamat'));
    await tester.pumpAndSettle();
    expect(repo.lastPoint, isNull);
  });

  testWidgets('GPS refusal explains and keeps the map usable', (tester) async {
    final repo = FakeAddresses();
    await tester.pumpWidget(
      _app(
        repo,
        _FakeLocator(
          const LocationUnavailable(
            'Izin lokasi ditolak. Buka pengaturan aplikasi untuk mengizinkan.',
            openSettings: true,
          ),
        ),
        page: AddressEditPage(initial: repo.items.first),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('pick-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick-location')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Izin lokasi ditolak'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.byKey(const Key('confirm-location')), findsOneWidget);
  });

  testWidgets('address list shows which addresses have a pin', (tester) async {
    final repo = FakeAddresses()
      ..items = [
        savedAddress(point: _home),
        savedAddress(id: 2, label: 'Kantor', primary: false),
      ];
    await tester.pumpWidget(_app(repo, _FakeLocator(_home)));
    await tester.pumpAndSettle();
    expect(find.text('Titik peta tersimpan'), findsOneWidget);
    expect(find.text('Belum ada titik peta'), findsOneWidget);
  });

  for (final mode in Brightness.values) {
    testWidgets('picker and form fit 320 wide / $mode', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeAddresses()..items = [savedAddress(point: _home)];
      await tester.pumpWidget(
        _app(
          repo,
          _FakeLocator(_home),
          page: AddressEditPage(initial: repo.items.first),
          mode: mode,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('change-location')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('change-location')));
      await tester.pumpAndSettle();
      final ex = tester.takeException();
      if (ex != null) debugPrint('DBG ${(ex as FlutterError).toStringDeep()}');
      expect(ex, isNull);
      expect(find.byKey(const Key('confirm-location')), findsOneWidget);
    });
  }
}
