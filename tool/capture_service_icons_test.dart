import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/providers.dart';
import 'package:sparkleen_mobile/core/settings/appearance_settings.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/core/widgets/app_card.dart';
import 'package:sparkleen_mobile/core/widgets/service_artwork.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/data/layanan.dart';
import 'package:sparkleen_mobile/features/loyalitas/application/loyalty_controller.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';
import 'package:sparkleen_mobile/main.dart';

import '../test/support/address_fakes.dart';
import '../test/support/auth_fakes.dart';
import '../test/support/engagement_fakes.dart';
import '../test/support/home_fakes.dart';
import '../test/support/redesign_fixtures.dart';

/// Captures the home service grid and a keyword gallery for review.
/// flutter test tool/capture_service_icons_test.dart --dart-define=OUT=/tmp/x
const _names = [
  'Cuci Kering',
  'Cuci Setrika',
  'Setrika Saja',
  'Cuci + Setrika Kilat',
  'Cuci Saja',
  'Cuci Lipat',
  'Cuci Sepatu',
  'Cuci Tas',
  'Bedcover',
  'Karpet per m²',
  'Cuci Boneka',
  'Gorden',
  'Dry Clean Jas',
  'Cuci Helm',
  'Handuk',
  'Setrika Premium Wangi',
  'Pengering',
  'Paket Hemat',
];

final _layanan = [
  for (final (i, n) in _names.indexed)
    Layanan(id: i + 1, nama: n, hargaPerKg: 6000 + i * 500, estimasiHari: 2),
];

Future<void> _save(WidgetTester tester, GlobalKey key, String name) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
      "${const String.fromEnvironment('OUT', defaultValue: '/tmp/service-icons')}/$name.png",
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    final inter = FontLoader('Inter');
    for (final w in [400, 500, 600, 700]) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$w.ttf'));
    }
    await inter.load();
    for (final family in ['SparkleenIcons', 'SparkleenIconsFill']) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/icons/$family.ttf'))).load();
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('home services ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ProviderScope(
            overrides: [
              initialThemeModeProvider.overrideWithValue(
                brightness == Brightness.dark
                    ? ThemeMode.dark
                    : ThemeMode.light,
              ),
              addressRepositoryProvider.overrideWithValue(FakeAddresses()),
              tokenStorageProvider.overrideWithValue(FakeTokenStorage('demo')),
              loyaltyRepositoryProvider.overrideWithValue(FakeLoyalty()),
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
              homeRepositoryProvider.overrideWithValue(
                FakeHomeRepository()
                  ..layananResult = _layanan
                  ..pesananAktifResult = testTransaksiAktif,
              ),
              transaksiRepositoryProvider.overrideWithValue(
                redesignTransaksiRepository(),
              ),
            ],
            child: const SparkleenApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Cuci Kering'), 200);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      await _save(tester, key, 'home-${brightness.name}');
    });

    testWidgets('gallery ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(brightness: brightness),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final n in _names)
                      SizedBox(
                        width: 116,
                        child: AppCard(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              ServiceArtwork(name: n, width: 96, height: 84),
                              const SizedBox(height: 6),
                              Text(
                                n,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _save(tester, key, 'gallery-${brightness.name}');
    });
  }
}
