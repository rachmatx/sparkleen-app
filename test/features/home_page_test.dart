import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sparkleen_mobile/core/api/api_exception.dart';
import 'package:sparkleen_mobile/core/theme/app_theme.dart';
import 'package:sparkleen_mobile/core/widgets/status_chip.dart';
import 'package:sparkleen_mobile/features/auth/application/auth_controller.dart';
import 'package:sparkleen_mobile/features/home/application/home_providers.dart';
import 'package:sparkleen_mobile/features/home/presentation/home_page.dart';

import 'package:sparkleen_mobile/features/jemput/data/pickup_repository.dart';
import 'package:sparkleen_mobile/features/pesanan/data/transaksi_ringkas.dart';

import '../support/auth_fakes.dart';
import '../support/home_fakes.dart';

class _AuthenticatedAuthController extends AuthController {
  @override
  Future<AuthState> build() async => const AuthAuthenticated(testPelanggan);
}

Widget _buildPage(FakeHomeRepository repository) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      homeRepositoryProvider.overrideWithValue(repository),
      authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
    ],
    child: MaterialApp(theme: buildAppTheme(), home: const HomePage()),
  );
}

Widget _buildRouterPage(FakeHomeRepository repository) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomePage()),
      GoRoute(
        path: '/jemput/baru',
        builder: (context, state) => Scaffold(
          body: Text('form layanan ${state.uri.queryParameters['layanan']}'),
        ),
      ),
    ],
  );
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      homeRepositoryProvider.overrideWithValue(repository),
      authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
    ],
    child: MaterialApp.router(theme: buildAppTheme(), routerConfig: router),
  );
}

Future<void> _settleData(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('beranda menampilkan empty state saat data kosong', (
    tester,
  ) async {
    await tester.pumpWidget(_buildPage(FakeHomeRepository()));
    await _settleData(tester);

    expect(find.text('Halo, Budi Santoso.'), findsOneWidget);
    expect(find.text('Belum ada pesanan aktif.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Belum ada layanan tersedia.'),
      200,
    );
    expect(find.text('Belum ada layanan tersedia.'), findsOneWidget);
  });

  testWidgets('beranda menampilkan pesanan aktif dan katalog layanan', (
    tester,
  ) async {
    final repository = FakeHomeRepository()
      ..layananResult = testLayanan
      ..pesananAktifResult = testTransaksiAktif;

    await tester.pumpWidget(_buildPage(repository));
    await _settleData(tester);

    expect(find.text('LAU/20261021/0001'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StatusChip),
        matching: find.text('Diproses'),
      ),
      findsOneWidget,
    );
    expect(find.text('15 poin'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Cuci Kering'), 200);
    expect(find.text('Cuci Kering'), findsOneWidget);
    expect(find.textContaining('7.000'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('sparkleen laundry'), 200);
    expect(find.text('sparkleen laundry'), findsOneWidget);
    expect(find.text('4 transaksi'), findsNothing);
  });

  testWidgets(
    'beranda menjadi pusat status: penjemputan, siap diambil, semua aktif',
    (tester) async {
      TransaksiRingkas order(int id, String status, String label) =>
          TransaksiRingkas(
            id: id,
            noNota: 'NOTA-$id',
            tglMasuk: DateTime.parse('2026-12-10T09:00:00+07:00'),
            totalBerat: 2,
            grandTotal: 14000,
            status: status,
            statusLabel: label,
          );
      final repository = FakeHomeRepository()
        ..penjemputanResult = PickupRequest(
          id: 5,
          status: 'menunggu',
          service: 'Cuci Kering',
          estimatedWeight: 3,
          estimatedPrice: 21000,
          address: 'Jl. Melati No. 7',
          scheduledAt: DateTime.parse('2026-12-14T00:00:00+07:00'),
          slot: 'pagi',
        )
        ..siapDiambilResult = [order(1, 'selesai', 'Siap Diambil')]
        ..pesananAktifResult = order(2, 'proses', 'Dicuci')
        ..lainnyaAktifResult = [
          order(3, 'menunggu', 'Diterima'),
          order(4, 'menunggu', 'Diterima'),
        ];

      await tester.pumpWidget(_buildPage(repository));
      await _settleData(tester);

      expect(find.byKey(const Key('home-pickup-status')), findsOneWidget);
      expect(find.text('Menunggu konfirmasi'), findsOneWidget);
      expect(find.text('Penjemputan Cuci Kering'), findsOneWidget);
      // Siap diambil diprioritaskan sebagai kartu utama.
      expect(find.text('Ambil di outlet'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('NOTA-3'), 200);
      expect(find.text('NOTA-2'), findsOneWidget);
      expect(find.text('NOTA-3'), findsOneWidget);
      // Maksimal tiga pesanan; sisanya diringkas.
      expect(find.text('NOTA-4'), findsNothing);
      expect(find.text('Lihat 1 pesanan lainnya'), findsOneWidget);
      expect(find.text('Belum ada pesanan aktif.'), findsNothing);
    },
  );

  testWidgets('sheet layanan membuka form jemput dengan layanan terpilih', (
    tester,
  ) async {
    final repository = FakeHomeRepository()..layananResult = testLayanan;

    await tester.pumpWidget(_buildRouterPage(repository));
    await _settleData(tester);

    await tester.scrollUntilVisible(find.text('Cuci Kering'), 200);
    await tester.ensureVisible(find.text('Cuci Kering'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuci Kering'));
    await tester.pumpAndSettle();

    final cta = find.byKey(const Key('service-pickup'));
    expect(cta, findsOneWidget);
    expect(find.text('Jemput dengan layanan ini'), findsOneWidget);
    await tester.ensureVisible(cta);
    await tester.tap(cta);
    await tester.pumpAndSettle();

    expect(find.text('form layanan 1'), findsOneWidget);
    expect(find.text('Jemput dengan layanan ini'), findsNothing);
  });

  testWidgets('beranda menampilkan error dan tombol coba lagi', (tester) async {
    final repository = FakeHomeRepository()
      ..layananError = const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Gagal memuat layanan.',
      );

    await tester.pumpWidget(_buildPage(repository));
    await _settleData(tester);

    await tester.scrollUntilVisible(find.text('Gagal memuat layanan.'), 200);
    expect(find.text('Gagal memuat layanan.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });
}
