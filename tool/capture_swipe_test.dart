// Renders the swipe navigation states for review:
// flutter test tool/capture_swipe_test.dart \
//   --dart-define=UI_AUDIT_OUTPUT=/tmp/swipe
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/providers.dart';
import 'package:sparkleen_mobile/core/router/app_router.dart';
import 'package:sparkleen_mobile/core/settings/appearance_settings.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/alamat/presentation/address_page.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/presentation/home_page.dart';
import 'package:sparkleen_mobile/features/loyalitas/application/loyalty_controller.dart';
import 'package:sparkleen_mobile/features/notifikasi/application/notification_controller.dart';
import 'package:sparkleen_mobile/features/notifikasi/data/notification_repository.dart';
import 'package:sparkleen_mobile/features/notifikasi/presentation/notification_page.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';
import 'package:sparkleen_mobile/main.dart';

import '../test/support/address_fakes.dart';
import '../test/support/auth_fakes.dart';
import '../test/support/engagement_fakes.dart';
import '../test/support/home_fakes.dart';
import '../test/support/pesanan_fakes.dart';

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

const _out = String.fromEnvironment(
  'UI_AUDIT_OUTPUT',
  defaultValue: '/tmp/swipe',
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

  Future<void> precache(WidgetTester tester, GlobalKey key) async {
    final providers = find
        .byType(Image)
        .evaluate()
        .map((el) => (el.widget as Image).image)
        .toSet();
    await tester.runAsync(
      () => Future.wait(
        providers.map(
          (provider) => precacheImage(provider, key.currentContext!),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> shot(
    WidgetTester tester,
    GlobalKey key,
    Brightness brightness,
    String name,
  ) async {
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$_out/${brightness.name}/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
    });
  }

  /// Menahan jari di tengah geseran agar keadaan "sedang digeser" terekam.
  Future<TestGesture> holdDrag(
    WidgetTester tester,
    Finder on,
    double dx,
  ) async {
    final gesture = await tester.startGesture(tester.getCenter(on));
    const steps = 12;
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(dx / steps, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 300));
    return gesture;
  }

  void setSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (final brightness in Brightness.values) {
    testWidgets('tabs and order segments / ${brightness.name}', (tester) async {
      setSize(tester);
      final key = GlobalKey();
      final orders = FakeTransaksiRepository(
        results: {
          'aktif:1': [
            testTransaksiAktif,
            testTransaksi(2, status: 'proses', label: 'Dicuci'),
            testTransaksi(3, status: 'setrika', label: 'Disetrika'),
          ],
          'selesai:1': [
            testTransaksi(5, status: 'selesai', label: 'Siap diambil'),
            testTransaksi(6, status: 'diambil', label: 'Selesai'),
          ],
        },
      );
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          tokenStorageProvider.overrideWithValue(FakeTokenStorage('demo')),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          homeRepositoryProvider.overrideWithValue(
            FakeHomeRepository()
              ..layananResult = testLayanan
              ..pesananAktifResult = testTransaksiAktif,
          ),
          transaksiRepositoryProvider.overrideWithValue(orders),
          loyaltyRepositoryProvider.overrideWithValue(FakeLoyalty()),
          notificationRepositoryProvider.overrideWithValue(FakeNotifications()),
          initialThemeModeProvider.overrideWithValue(
            brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
          ),
        ],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: UncontrolledProviderScope(
            container: c,
            child: const SparkleenApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await precache(tester, key);
      await tester.pumpAndSettle();

      var gesture = await holdDrag(tester, find.byType(HomePage), -170);
      await shot(tester, key, brightness, '1-tab-beranda-ke-pesanan');
      await gesture.up();
      await tester.pumpAndSettle();

      c.read(routerProvider).go('/pesanan');
      await tester.pumpAndSettle();
      await shot(tester, key, brightness, '2-pesanan-aktif');

      final scopes = find.byKey(const Key('pesanan-scope-pages'));
      gesture = await holdDrag(tester, scopes, -190);
      await shot(tester, key, brightness, '3-segmen-sedang-digeser');
      // Lewati separuh lebar agar halaman berlabuh di Selesai.
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pumpAndSettle();
      await shot(tester, key, brightness, '4-pesanan-selesai');
      expect(tester.takeException(), isNull);
    });

    testWidgets('notification and address swipes / ${brightness.name}', (
      tester,
    ) async {
      setSize(tester);
      final key = GlobalKey();
      final notifications = FakeNotifications()
        ..current = NotificationList(
          items: [
            testNotification(100),
            testNotification(99),
            testNotification(98, read: true),
          ],
          unread: 2,
          latestId: 100,
        );
      final addresses = FakeAddresses()
        ..items = [
          savedAddress(),
          savedAddress(
            id: 2,
            label: 'Kantor',
            primary: false,
            address: 'Jl. Margonda Raya No. 100, Depok',
          ),
        ];
      Widget app(Widget home) => RepaintBoundary(
        key: key,
        child: ProviderScope(
          retry: (_, _) => null,
          overrides: [
            notificationRepositoryProvider.overrideWithValue(notifications),
            addressRepositoryProvider.overrideWithValue(addresses),
            authControllerProvider.overrideWith(_Auth.new),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(brightness: brightness),
            home: home,
          ),
        ),
      );

      await tester.pumpWidget(app(const NotificationPage()));
      await tester.pumpAndSettle();
      var gesture = await holdDrag(
        tester,
        find.byKey(const ValueKey('notification-swipe-100')),
        -150,
      );
      await shot(tester, key, brightness, '5-notifikasi-geser-dibaca');
      await gesture.up();
      await tester.pumpAndSettle();
      // Tunggu snackbar "Ditandai sudah dibaca" hilang.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.pumpWidget(app(const AddressPage()));
      await tester.pumpAndSettle();
      final kantor = find.ancestor(
        of: find.text('Kantor'),
        matching: find.byType(Dismissible),
      );
      gesture = await holdDrag(tester, kantor, 150);
      await shot(tester, key, brightness, '6-alamat-geser-utama');
      await gesture.cancel();
      await tester.pumpAndSettle();
      gesture = await holdDrag(tester, kantor, -150);
      await shot(tester, key, brightness, '7-alamat-geser-hapus');
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
