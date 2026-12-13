import '../../../core/theme/app_icons.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_assets.dart';
import '../../../core/utils/contact_links.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_artwork.dart';
import '../../../core/widgets/service_artwork.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/sync/customer_refresh.dart';
import '../../auth/application/auth_controller.dart';
import 'widgets/customer_header.dart';
import '../../jemput/data/pickup_repository.dart';
import 'widgets/outlet_map_preview.dart';
import '../../pesanan/data/transaksi_ringkas.dart';
import '../../pesanan/presentation/widgets/transaksi_card.dart';
import '../../pesanan/presentation/widgets/order_stages.dart';
import '../application/home_providers.dart';
import '../data/layanan.dart';
import '../data/outlet_info.dart';
import '../data/status_beranda.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _refresh(WidgetRef ref) =>
      ref.read(customerRefreshProvider.notifier).refresh();

  Future<void> _copyWhatsapp(BuildContext context, OutletInfo outlet) async {
    if (outlet.noWa.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: outlet.noWa));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nomor WhatsApp disalin: ${outlet.noWa}')),
    );
  }

  Uri? _outletMapsUri(OutletInfo outlet) => mapsUri(
    name: outlet.nama,
    address: outlet.alamat,
    latitude: outlet.latitude,
    longitude: outlet.longitude,
  );

  Future<void> _openContact(
    BuildContext context,
    WidgetRef ref, {
    required Uri? uri,
    required String failMessage,
    String? fallbackCopy,
  }) async {
    if (uri == null) return;
    final opened = await ref.read(externalLinkOpenerProvider)(uri);
    if (opened || !context.mounted) return;
    if (fallbackCopy != null && fallbackCopy.trim().isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: fallbackCopy));
      if (!context.mounted) return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(failMessage)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final pelanggan = auth is AuthAuthenticated ? auth.pelanggan : null;
    final nama = pelanggan?.nama.isNotEmpty == true
        ? pelanggan!.nama
        : 'Pelanggan';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppBackdrop(
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                const CustomerHeader(),
                if (ref.watch(customerRefreshProvider).failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Pembaruan belum lengkap. Data terakhir tetap ditampilkan; tarik untuk mencoba lagi.',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                const SizedBox(height: 20),
                _WelcomeHeader(nama: nama),
                const SizedBox(height: 16),
                AppCard(
                  color: colors.primaryContainer,
                  onTap: () => context.push('/jemput'),
                  padding: const EdgeInsets.fromLTRB(20, 18, 8, 18),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Laundry tanpa repot.',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Kami jemput dari rumahmu.',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: () => context.push('/jemput'),
                                child: const Text('Jadwalkan jemput'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (MediaQuery.textScalerOf(context).scale(14) < 20)
                          AppArtwork(
                            asset: AppAssets.pickup,
                            width: constraints.maxWidth < 310 ? 108 : 128,
                            height: 116,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Status pesanan',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/pesanan'),
                      child: const Text('Semua'),
                    ),
                  ],
                ),
                AsyncValueView<StatusBeranda>(
                  value: ref.watch(statusBerandaProvider),
                  loadingBuilder: (context) =>
                      const LoadingList(itemCount: 1, itemHeight: 210),
                  onRetry: () => ref.invalidate(statusBerandaProvider),
                  isEmpty: (status) => status.isEmpty,
                  emptyBuilder: (context) => EmptyState(
                    message: 'Belum ada pesanan aktif.',
                    icon: AppIcons.local_laundry_service_outlined,
                    illustrationAsset: AppAssets.emptyActiveOrder,
                    actionLabel: 'Lihat riwayat',
                    onAction: () => context.go('/pesanan'),
                  ),
                  builder: (context, status) => _StatusHub(status: status),
                ),
                const SizedBox(height: 14),
                Text('Layanan', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                AsyncValueView<List<Layanan>>(
                  value: ref.watch(layananProvider),
                  loadingBuilder: (context) =>
                      const LoadingList(itemCount: 2, itemHeight: 100),
                  onRetry: () => ref.invalidate(layananProvider),
                  isEmpty: (layanan) => layanan.isEmpty,
                  emptyBuilder: (context) => const EmptyState(
                    message: 'Belum ada layanan tersedia.',
                    icon: AppIcons.local_laundry_service_outlined,
                  ),
                  builder: (context, layanan) => LayoutBuilder(
                    builder: (context, constraints) {
                      final twoColumns =
                          constraints.maxWidth >= 330 &&
                          MediaQuery.textScalerOf(context).scale(14) <= 18;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final item in layanan)
                            SizedBox(
                              width: twoColumns
                                  ? (constraints.maxWidth - 10) / 2
                                  : constraints.maxWidth,
                              child: _ServiceCard(layanan: item),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Biaya mengikuti berat dan layanan yang tercatat di nota.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                AsyncValueView<OutletInfo>(
                  value: ref.watch(outletProvider),
                  onRetry: () => ref.invalidate(outletProvider),
                  loadingBuilder: (_) =>
                      const LoadingList(itemCount: 1, itemHeight: 84),
                  builder: (context, outlet) => AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              AppIcons.storefront_outlined,
                              color: colors.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    outlet.nama.isEmpty
                                        ? 'Outlet Sparkleen'
                                        : outlet.nama,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  if (outlet.alamat.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      outlet.alamat,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                  if (outlet.jamBuka.isNotEmpty &&
                                      outlet.jamTutup.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Jam operasional ${outlet.jamBuka}–${outlet.jamTutup}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (outlet.hasCoordinates) ...[
                          const SizedBox(height: 14),
                          OutletMapPreview(
                            outlet: outlet,
                            onOpen: () => _openContact(
                              context,
                              ref,
                              uri: _outletMapsUri(outlet),
                              fallbackCopy: outlet.alamat,
                              failMessage: 'Peta belum bisa dibuka. Alamat outlet disalin.',
                            ),
                          ),
                        ],
                        if (whatsappUri(outlet.noWa) != null ||
                            _outletMapsUri(outlet) != null) ...[
                          const SizedBox(height: 14),
                          if (whatsappUri(outlet.noWa) != null)
                            FilledButton.tonalIcon(
                              onPressed: () => _openContact(
                                context,
                                ref,
                                uri: whatsappUri(outlet.noWa),
                                fallbackCopy: outlet.noWa,
                                failMessage:
                                    'WhatsApp belum bisa dibuka. Nomor ${outlet.noWa} disalin.',
                              ),
                              onLongPress: () => _copyWhatsapp(context, outlet),
                              icon: const Icon(
                                AppIcons.whatsapp_logo,
                                size: 18,
                              ),
                              label: const Text('Chat WhatsApp'),
                            ),
                          if (whatsappUri(outlet.noWa) != null)
                            const SizedBox(height: 8),
                          Row(
                            children: [
                              if (phoneUri(outlet.noWa) != null)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openContact(
                                      context,
                                      ref,
                                      uri: phoneUri(outlet.noWa),
                                      fallbackCopy: outlet.noWa,
                                      failMessage:
                                          'Aplikasi telepon belum bisa dibuka. Nomor ${outlet.noWa} disalin.',
                                    ),
                                    icon: const Icon(AppIcons.phone, size: 18),
                                    label: const Text('Telepon'),
                                  ),
                                ),
                              if (phoneUri(outlet.noWa) != null &&
                                  _outletMapsUri(outlet) != null)
                                const SizedBox(width: 8),
                              if (_outletMapsUri(outlet) != null)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openContact(
                                      context,
                                      ref,
                                      uri: _outletMapsUri(outlet),
                                      fallbackCopy: outlet.alamat,
                                      failMessage: 'Peta belum bisa dibuka. Alamat outlet disalin.',
                                    ),
                                    icon: const Icon(
                                      AppIcons.map_trifold,
                                      size: 18,
                                    ),
                                    label: const Text('Buka peta'),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'sparkleen laundry',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({required this.nama});
  final String nama;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Halo, $nama.', style: text.headlineMedium),
        const SizedBox(height: 4),
        Text('Cucian terurus, waktumu kembali.', style: text.bodyMedium),
      ],
    );
  }
}

/// Semua yang sedang berjalan, diurutkan dari yang paling butuh perhatian:
/// penjemputan aktif, cucian siap diambil, lalu pesanan yang masih diproses.
class _StatusHub extends StatelessWidget {
  const _StatusHub({required this.status});
  final StatusBeranda status;

  static const _maxPesanan = 3;

  @override
  Widget build(BuildContext context) {
    final pesanan = status.pesanan;
    final shown = pesanan.take(_maxPesanan).toList();
    final hidden = pesanan.length - shown.length;
    final pickup = status.penjemputan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pickup != null)
          _PickupStatusCard(
            request: pickup,
            onTap: () => context.push('/jemput'),
          ),
        for (final (index, transaksi) in shown.indexed) ...[
          if (index > 0 || pickup != null) const SizedBox(height: 12),
          if (index == 0)
            _ActiveOrderCard(
              transaksi: transaksi,
              onTap: () => context.push('/pesanan/${transaksi.id}'),
            )
          else
            TransaksiCard(
              transaksi: transaksi,
              onTap: () => context.push('/pesanan/${transaksi.id}'),
            ),
        ],
        if (hidden > 0)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('status-lihat-semua'),
              onPressed: () => context.go('/pesanan'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(AppIcons.chevron_right_rounded, size: 18),
              label: Text('Lihat $hidden pesanan lainnya'),
            ),
          ),
      ],
    );
  }
}

class _PickupStatusCard extends StatelessWidget {
  const _PickupStatusCard({required this.request, required this.onTap});
  final PickupRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppCard(
      key: const Key('home-pickup-status'),
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            AppIcons.calendar_today_outlined,
            color: colors.primary,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusChip(status: request.status, label: request.statusLabel),
                const SizedBox(height: 4),
                Text(
                  'Penjemputan ${request.service}'.trim(),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatTanggalSingkat(request.scheduledAt)} · ${request.slotLabel}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(AppIcons.chevron_right_rounded, size: 20, color: colors.primary),
        ],
      ),
    );
  }
}

class _ActiveOrderCard extends StatelessWidget {
  const _ActiveOrderCard({required this.transaksi, required this.onTap});
  final TransaksiRingkas transaksi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(
                status: transaksi.status,
                label: transaksi.customerStatusLabel,
              ),
              Text(transaksi.noNota, style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            transaksi.isSiapDiambil ? 'Cucian sudah siap' : 'Estimasi selesai',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            transaksi.isSiapDiambil
                ? 'Ambil di outlet'
                : transaksi.tglEstimasi == null
                ? 'Menunggu estimasi'
                : formatEstimasi(transaksi.tglEstimasi!),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          OrderStages(status: transaksi.status, workflow: transaksi.workflow),
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final cost = Text(
                '${formatBerat(transaksi.totalBerat)} · ${formatRupiah(transaksi.grandTotal)}',
                style: theme.textTheme.bodyMedium,
              );
              final detail = TextButton.icon(
                key: const Key('active-order-detail'),
                onPressed: onTap,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(left: 8),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(AppIcons.chevron_right_rounded, size: 18),
                label: const Text('Detail'),
              );
              if (MediaQuery.textScalerOf(context).scale(14) > 18) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cost,
                    Align(alignment: Alignment.centerRight, child: detail),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: cost),
                  detail,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.layanan});
  final Layanan layanan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ServiceArtwork(
                  name: layanan.nama,
                  assetKey: layanan.assetKey,
                  width: 100,
                  height: 86,
                ),
                const SizedBox(height: 16),
                Text(layanan.nama, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  '${formatRupiah(layanan.hargaPerKg)} per kg · Estimasi ${layanan.estimasiHari} hari',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  'Total cucian mengikuti berat dan layanan yang tercatat pada nota.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('service-pickup'),
                  label: 'Jemput dengan layanan ini',
                  icon: AppIcons.local_shipping_outlined,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    context.push('/jemput/baru?layanan=${layanan.id}');
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(3),
            child: ServiceArtwork(
              name: layanan.nama,
              assetKey: layanan.assetKey,
              width: double.infinity,
              height: 78,
            ),
          ),
          const SizedBox(height: 4),
          Text(layanan.nama, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            formatRupiah(layanan.hargaPerKg),
            style: theme.textTheme.titleSmall,
          ),
          Text(
            'per kg · ${layanan.estimasiHari} hari',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
