import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sparkleen_mobile/features/pesanan/application/pesanan_controller.dart';

import '../support/pesanan_fakes.dart';

void main() {
  test('build memuat halaman pertama scope aktif', () async {
    final repository = FakeTransaksiRepository(
      results: {
        'aktif:1': [testTransaksi(1)],
      },
    );
    final container = ProviderContainer.test(
      overrides: [transaksiRepositoryProvider.overrideWithValue(repository)],
    );

    final state = await container.read(
      pesananControllerProvider(PesananScope.aktif).future,
    );

    expect(repository.calls, [(status: 'aktif', page: 1)]);
    expect(state.items.map((item) => item.id), [1]);
    expect(state.scope, PesananScope.aktif);
  });

  test(
    'tiap segmen punya daftar sendiri sehingga bisa digeser berdampingan',
    () async {
      final repository = FakeTransaksiRepository(
        results: {
          'aktif:1': [testTransaksi(1)],
          'selesai:1': [testTransaksi(2, status: 'selesai', label: 'Selesai')],
        },
      );
      final container = ProviderContainer.test(
        overrides: [transaksiRepositoryProvider.overrideWithValue(repository)],
      );
      final aktif = await container.read(
        pesananControllerProvider(PesananScope.aktif).future,
      );
      final selesai = await container.read(
        pesananControllerProvider(PesananScope.selesai).future,
      );

      expect(repository.calls, [
        (status: 'aktif', page: 1),
        (status: 'selesai', page: 1),
      ]);
      expect(aktif.items.map((item) => item.id), [1]);
      expect(selesai.scope, PesananScope.selesai);
      expect(selesai.items.map((item) => item.id), [2]);
      // Segmen aktif tidak tertimpa oleh segmen selesai.
      expect(
        container
            .read(pesananControllerProvider(PesananScope.aktif))
            .value!
            .items
            .map((item) => item.id),
        [1],
      );
    },
  );

  test('loadMore menambah item tanpa duplikat', () async {
    final repository = FakeTransaksiRepository(
      lastPage: 2,
      results: {
        'aktif:1': [testTransaksi(1)],
        // Backend bisa menggeser item antar halaman saat data berubah.
        'aktif:2': [testTransaksi(1), testTransaksi(3)],
      },
    );
    final container = ProviderContainer.test(
      overrides: [transaksiRepositoryProvider.overrideWithValue(repository)],
    );
    await container.read(pesananControllerProvider(PesananScope.aktif).future);

    await container
        .read(pesananControllerProvider(PesananScope.aktif).notifier)
        .loadMore();

    final state = container
        .read(pesananControllerProvider(PesananScope.aktif))
        .value!;
    expect(repository.calls.last, (status: 'aktif', page: 2));
    expect(state.items.map((item) => item.id), [1, 3]);
    expect(state.page, 2);
    expect(state.hasMore, isFalse);
  });

  test('loadMore tidak memanggil API saat halaman terakhir tercapai', () async {
    final repository = FakeTransaksiRepository(
      results: {
        'aktif:1': [testTransaksi(1)],
      },
    );
    final container = ProviderContainer.test(
      overrides: [transaksiRepositoryProvider.overrideWithValue(repository)],
    );
    await container.read(pesananControllerProvider(PesananScope.aktif).future);

    await container
        .read(pesananControllerProvider(PesananScope.aktif).notifier)
        .loadMore();

    expect(repository.calls, [(status: 'aktif', page: 1)]);
  });

  test('refresh mempertahankan scope dan kembali ke halaman pertama', () async {
    final repository = FakeTransaksiRepository(
      lastPage: 2,
      results: {
        'semua:1': [testTransaksi(1)],
        'semua:2': [testTransaksi(2)],
      },
    );
    final container = ProviderContainer.test(
      overrides: [transaksiRepositoryProvider.overrideWithValue(repository)],
    );
    const semua = PesananScope.semua;
    await container.read(pesananControllerProvider(semua).future);
    final controller = container.read(
      pesananControllerProvider(semua).notifier,
    );
    await controller.loadMore();

    await controller.refresh();

    final state = container.read(pesananControllerProvider(semua)).value!;
    expect(repository.calls.last, (status: 'semua', page: 1));
    expect(state.scope, PesananScope.semua);
    expect(state.items.map((item) => item.id), [1]);
  });
}
