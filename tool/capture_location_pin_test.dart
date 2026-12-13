// Renders the map-pin screens for review:
// flutter test tool/capture_location_pin_test.dart \
//   --dart-define=UI_AUDIT_OUTPUT=/tmp/location-pin
// Map tiles are switched off (offline backdrop); the real app shows OSM.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/map/device_location.dart';
import 'package:sparkleen_mobile/core/map/geo_point.dart';
import 'package:sparkleen_mobile/core/map/map_tiles.dart';
import 'package:sparkleen_mobile/core/providers.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/alamat/presentation/address_page.dart';
import 'package:sparkleen_mobile/features/alamat/presentation/location_picker_page.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/jemput/application/pickup_controller.dart';
import 'package:sparkleen_mobile/features/jemput/presentation/pickup_form_page.dart';

import '../test/features/pickup_test.dart' show FakePickupRepository;
import '../test/support/address_fakes.dart';
import '../test/support/auth_fakes.dart';
import '../test/support/home_fakes.dart';

class _Auth extends AuthController {
  @override
  Future<AuthState> build() async => const AuthAuthenticated(testPelanggan);
  @override
  Future<void> refreshMe() async {}
}

class _Locator extends DeviceLocator {
  @override
  Future<GeoPoint> current() async => _home;
}

class _AuditBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

const _home = GeoPoint(-6.402484, 106.794243);

void main() {
  _AuditBinding();
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    final inter = FontLoader('Inter');
    for (final w in [400, 500, 600, 700]) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$w.ttf'));
    }
    await inter.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    for (final family in ['SparkleenIcons', 'SparkleenIconsFill']) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/icons/$family.ttf'))).load();
    }
  });

  FakeAddresses addresses() => FakeAddresses()
    ..items = [
      savedAddress(point: _home),
      savedAddress(
        id: 2,
        label: 'Kantor',
        primary: false,
        address: 'Jl. Margonda Raya No. 100, Depok',
      ),
    ];

  final cases = <String, Widget Function(FakeAddresses)>{
    '1-daftar-alamat': (_) => const AddressPage(),
    '2-form-belum-ada-titik': (r) => AddressEditPage(initial: r.items[1]),
    '3-peta-pilih-titik': (_) => const LocationPickerPage(initial: _home),
    '4-form-titik-tersimpan': (r) => AddressEditPage(initial: r.items[0]),
    '5-form-jemput': (_) => const PickupFormPage(),
  };

  for (final brightness in Brightness.values) {
    for (final entry in cases.entries) {
      testWidgets('${entry.key} / ${brightness.name}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = addresses();
        if (entry.key == '5-form-jemput') {
          repo.items = [savedAddress()];
        }
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ProviderScope(
              retry: (_, _) => null,
              overrides: [
                addressRepositoryProvider.overrideWithValue(repo),
                authControllerProvider.overrideWith(_Auth.new),
                deviceLocatorProvider.overrideWithValue(_Locator()),
                mapTilesEnabledProvider.overrideWithValue(false),
                pickupRepositoryProvider.overrideWithValue(
                  FakePickupRepository(),
                ),
                homeRepositoryProvider.overrideWithValue(
                  FakeHomeRepository()..layananResult = testLayanan,
                ),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildAppTheme(brightness: brightness),
                home: entry.value(repo),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (entry.key == '5-form-jemput') {
          await tester.scrollUntilVisible(
            find.byKey(const Key('pickup-add-pin')),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -120),
          );
          await tester.pumpAndSettle();
        }
        if (entry.key == '4-form-titik-tersimpan') {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -200),
          );
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            "${const String.fromEnvironment('UI_AUDIT_OUTPUT', defaultValue: '/tmp/location-pin')}/${brightness.name}/${entry.key}.png",
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }
}
