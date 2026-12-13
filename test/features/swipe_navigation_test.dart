import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/providers.dart';
import 'package:sparkleen_mobile/core/router/app_router.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/features/alamat/application/address_controller.dart';
import 'package:sparkleen_mobile/features/alamat/presentation/address_page.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/presentation/home_page.dart';
import 'package:sparkleen_mobile/features/loyalitas/application/loyalty_controller.dart';
import 'package:sparkleen_mobile/features/notifikasi/application/notification_controller.dart';
import 'package:sparkleen_mobile/features/notifikasi/presentation/notification_page.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';
import 'package:sparkleen_mobile/features/profil/presentation/profil_page.dart';
import 'package:sparkleen_mobile/main.dart';

import '../support/address_fakes.dart';
import '../support/auth_fakes.dart';
import '../support/engagement_fakes.dart';
import '../support/home_fakes.dart';
import '../support/pesanan_fakes.dart';
import '../support/redesign_fixtures.dart';

class _SignedIn extends AuthController {
  @override
  Future<AuthState> build() async => const AuthAuthenticated(testPelanggan);
  @override
  Future<void> refreshMe() async {}
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  Future<(ProviderContainer, FakeTransaksiRepository)> launch(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final orders = redesignTransaksiRepository()
      ..results['selesai:1'] = [
        testTransaksi(5, status: 'selesai', label: 'Selesai'),
      ];
    final c = ProviderContainer.test(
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
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const SparkleenApp()),
    );
    await tester.pumpAndSettle();
    return (c, orders);
  }

  String location(ProviderContainer c) =>
      c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  Future<void> swipe(WidgetTester tester, Finder on, double dx) async {
    await tester.fling(on, Offset(dx, 0), 1200);
    await tester.pumpAndSettle();
  }

  final shell = find.byKey(const Key('shell-page-view'));
  final scopes = find.byKey(const Key('pesanan-scope-pages'));

  testWidgets('main tabs follow horizontal swipes and navbar taps', (
    tester,
  ) async {
    final (c, _) = await launch(tester);
    expect(location(c), '/beranda');
    expect(find.byType(HomePage), findsOneWidget);

    // Beranda → Pesanan dengan geser ke kiri.
    await swipe(tester, find.byType(HomePage), -300);
    expect(location(c), '/pesanan');
    expect(selectedTab(tester), 1);

    // Tap Profil di navbar: halaman bergeser dan tab ikut aktif.
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    expect(location(c), '/profil');
    expect(find.byType(ProfilPage).hitTestable(), findsOneWidget);

    // Profil → Pesanan dengan geser ke kanan; tidak ada tab setelah Profil.
    await swipe(tester, find.byType(ProfilPage), -300);
    expect(location(c), '/profil');
    await swipe(tester, find.byType(ProfilPage), 300);
    expect(location(c), '/pesanan');

    // Deep link biasa tetap menggerakkan halaman.
    c.read(routerProvider).go('/beranda');
    await tester.pumpAndSettle();
    expect(find.byType(HomePage).hitTestable(), findsOneWidget);
    expect(shell, findsOneWidget);
  });

  testWidgets('order segments swipe and hand off to neighbouring tabs', (
    tester,
  ) async {
    final (c, orders) = await launch(tester);
    c.read(routerProvider).go('/pesanan');
    await tester.pumpAndSettle();
    expect(find.text(testTransaksiAktif.noNota).hitTestable(), findsOneWidget);
    expect(orders.calls.where((call) => call.status == 'selesai'), isEmpty);

    // Aktif → Selesai: segmen baru dimuat saat dibuka, bukan sebelumnya.
    await swipe(tester, scopes, -300);
    expect(location(c), '/pesanan');
    expect(orders.calls, contains((status: 'selesai', page: 1)));
    expect(find.text(testTransaksi(5).noNota).hitTestable(), findsOneWidget);

    // Selesai → Semua lewat tap tetap jalan.
    await tester.tap(find.widgetWithText(TextButton, 'Semua'));
    await tester.pumpAndSettle();
    expect(orders.calls, contains((status: 'semua', page: 1)));

    // Di segmen terakhir, geser kiri sekali lagi pindah ke tab Profil.
    await swipe(tester, scopes, -300);
    expect(location(c), '/profil');

    // Kembali ke Pesanan: segmen Semua masih terpilih (state tetap hidup).
    await swipe(tester, find.byType(ProfilPage), 300);
    expect(location(c), '/pesanan');
    final semua = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.widgetWithText(TextButton, 'Semua'),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semua.properties.selected, isTrue);

    // Kembali ke Aktif, lalu geser kanan di segmen pertama → Beranda.
    await tester.tap(find.widgetWithText(TextButton, 'Aktif'));
    await tester.pumpAndSettle();
    await swipe(tester, scopes, 300);
    expect(location(c), '/beranda');
  });

  testWidgets('swiping an unread notification marks it read', (tester) async {
    final notifications = FakeNotifications();
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const NotificationPage())],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          notificationRepositoryProvider.overrideWithValue(notifications),
        ],
        child: MaterialApp.router(theme: buildAppTheme(), routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Geser notifikasi'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('notification-swipe-100')),
      const Offset(-260, 0),
    );
    await tester.pump();
    expect(find.text('Tandai dibaca'), findsWidgets);
    await tester.pumpAndSettle();

    expect(notifications.reads, 1);
    // Tidak ada lagi yang belum dibaca, jadi petunjuk geser ikut hilang.
    expect(find.textContaining('Geser notifikasi'), findsNothing);
    expect(find.text('Ditandai sudah dibaca'), findsOneWidget);
    // Kartu tetap ada; hanya status bacanya yang berubah.
    expect(
      find.byKey(const ValueKey('notification-swipe-100')),
      findsOneWidget,
    );
  });

  testWidgets('address cards swipe to set primary and to delete', (
    tester,
  ) async {
    final repo = FakeAddresses()
      ..items = [
        savedAddress(),
        savedAddress(id: 2, label: 'Kantor', primary: false),
      ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          addressRepositoryProvider.overrideWithValue(repo),
          authControllerProvider.overrideWith(_SignedIn.new),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const AddressPage()),
      ),
    );
    await tester.pumpAndSettle();
    final kantor = find.ancestor(
      of: find.text('Kantor'),
      matching: find.byType(Dismissible),
    );

    // Geser kanan: jadikan utama.
    await tester.drag(kantor, const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(repo.primaries, 1);
    expect(repo.items.firstWhere((a) => a.id == 2).isDefault, isTrue);

    // Geser kiri: dialog konfirmasi dulu; batal tidak menghapus.
    await tester.drag(kantor, const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus alamat?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 0);
    expect(find.text('Kantor'), findsOneWidget);

    await tester.drag(kantor, const Offset(-260, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);
    expect(find.text('Kantor'), findsNothing);
  });
}
