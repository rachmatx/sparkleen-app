// Renders the courier-fee screens for review:
// flutter test tool/capture_delivery_fee_test.dart \
//   --dart-define=UI_AUDIT_OUTPUT=/tmp/delivery-fee
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/map/geo_point.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/data/outlet_info.dart';
import 'package:sparkleen_mobile/features/jemput/application/pickup_controller.dart';
import 'package:sparkleen_mobile/features/jemput/presentation/pickup_form_page.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';
import 'package:sparkleen_mobile/features/pesanan/presentation/detail_pesanan_page.dart';

import '../test/features/pickup_test.dart' show FakePickupRepository;
import '../test/support/address_fakes.dart';
import '../test/support/auth_fakes.dart';
import '../test/support/home_fakes.dart';
import '../test/support/redesign_fixtures.dart';

class _Auth extends AuthController {
  @override
  Future<AuthState> build() async => const AuthAuthenticated(testPelanggan);
  @override
  Future<void> refreshMe() async {}
}

class _AuditBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

const _outlet = OutletInfo(
  nama: 'Sparkleen Laundry',
  noWa: '6281234567890',
  alamat: 'Jl. Contoh No. 1',
  latitude: -6.4025,
  longitude: 106.7942,
);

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

  for (final brightness in Brightness.values) {
    for (final name in ['1-form-jemput-antar', '2-detail-minta-antar']) {
      testWidgets('$name / ${brightness.name}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ProviderScope(
              retry: (_, _) => null,
              overrides: [
                addressRepositoryProvider.overrideWithValue(
                  FakeAddresses()
                    ..items = [
                      savedAddress(point: const GeoPoint(-6.3725, 106.7942)),
                    ],
                ),
                authControllerProvider.overrideWith(_Auth.new),
                pickupRepositoryProvider.overrideWithValue(
                  FakePickupRepository(),
                ),
                transaksiRepositoryProvider.overrideWithValue(
                  redesignTransaksiRepository(),
                ),
                homeRepositoryProvider.overrideWithValue(
                  FakeHomeRepository()
                    ..layananResult = testLayanan
                    ..outletResult = _outlet,
                ),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildAppTheme(brightness: brightness),
                home: name.startsWith('1')
                    ? const PickupFormPage()
                    : const DetailPesananPage(id: 87),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (name.startsWith('1')) {
          await tester.tap(find.byType(DropdownButtonFormField<int>));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cuci Kering').last);
          await tester.pumpAndSettle();
          await tester.enterText(find.byKey(const Key('pickup-weight')), '4,5');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(const Key('pickup-delivery-hint')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(find.byKey(const Key('pickup-mode-jemput_antar')));
          await tester.pumpAndSettle();
        } else {
          await tester.scrollUntilVisible(
            find.byKey(const Key('delivery-request')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(find.byKey(const Key('delivery-request')));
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
            "${const String.fromEnvironment('UI_AUDIT_OUTPUT', defaultValue: '/tmp/delivery-fee')}/${brightness.name}/$name.png",
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }
}
