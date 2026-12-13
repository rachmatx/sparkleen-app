import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/delivery/delivery_fee.dart';
import '../../../../core/map/geo_point.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../alamat/application/address_controller.dart';
import '../../../alamat/data/address_repository.dart';
import '../../../alamat/presentation/address_page.dart';
import '../../../home/application/home_providers.dart';
import '../../../home/data/outlet_info.dart';
import '../../application/pesanan_controller.dart';
import '../../data/transaksi_detail.dart';

GeoPoint? _outletPoint(OutletInfo? outlet) =>
    outlet != null && outlet.hasCoordinates
    ? GeoPoint(outlet.latitude!, outlet.longitude!)
    : null;

/// Delivery status for an order, or an offer to have it delivered
/// ("Antar saja") when the customer dropped it off at the outlet.
class DeliveryCard extends StatelessWidget {
  const DeliveryCard({
    super.key,
    required this.detail,
    required this.onChanged,
  });

  final TransaksiDetail detail;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final antar = detail.antar;
    if (antar == null && !detail.bisaMintaAntar) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        key: const Key('delivery-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  AppIcons.location_on_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    antar == null ? 'Mau diantar ke rumah?' : antar.mode.label,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (antar != null)
                  Text(antar.statusLabel, style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 6),
            if (antar == null) ...[
              Text(
                'Cucian bisa kami antar setelah selesai. Ongkir '
                '${formatRupiah(DeliveryMode.delivery.ratePerKm)}/km dari outlet.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const Key('delivery-request'),
                onPressed: () async {
                  final sent = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => DeliveryRequestSheet(orderId: detail.id),
                  );
                  if (sent == true) onChanged();
                },
                child: const Text('Minta antar'),
              ),
            ] else ...[
              Text(antar.alamat, style: theme.textTheme.bodySmall),
              if (antar.ongkir != null) ...[
                const SizedBox(height: 6),
                Text(
                  [
                    if (antar.jarakKm != null) formatJarak(antar.jarakKm!),
                    'Ongkir ${formatRupiah(antar.ongkir!)}',
                  ].join(' · '),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class DeliveryRequestSheet extends ConsumerStatefulWidget {
  const DeliveryRequestSheet({super.key, required this.orderId});
  final int orderId;

  @override
  ConsumerState<DeliveryRequestSheet> createState() =>
      _DeliveryRequestSheetState();
}

class _DeliveryRequestSheetState extends ConsumerState<DeliveryRequestSheet> {
  CustomerAddress? _address;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDefault();
  }

  Future<void> _loadDefault() async {
    try {
      final result = await ref.read(addressRepositoryProvider).list();
      if (!mounted) return;
      final defaults = result.items.where((a) => a.isDefault);
      setState(
        () => _address = defaults.isNotEmpty
            ? defaults.first
            : (result.items.isEmpty ? null : result.items.first),
      );
    } catch (_) {
      if (mounted) setState(() => _error = 'Alamat belum dapat dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose() async {
    final chosen = await Navigator.of(context).push<CustomerAddress>(
      MaterialPageRoute(builder: (_) => const AddressPage(select: true)),
    );
    if (chosen != null && mounted) {
      setState(() {
        _address = chosen;
        _error = null;
      });
    }
  }

  Future<void> _send(DeliveryFee? fee) async {
    final address = _address;
    if (address == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(transaksiRepositoryProvider)
          .requestDelivery(widget.orderId, addressId: address.id, fee: fee);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permintaan antar terkirim. Tunggu konfirmasi outlet.'),
        ),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.statusCode == 404 || e.statusCode == 405
            ? 'Outlet belum membuka permintaan antar dari aplikasi. '
                  'Hubungi outlet untuk minta diantar.'
            : e.message,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Permintaan belum terkirim. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fee = DeliveryFee.estimate(
      mode: DeliveryMode.delivery,
      outlet: _outletPoint(ref.watch(outletProvider).value),
      customer: _address?.point,
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Antar ke alamatmu', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Antar saja · ${formatRupiah(DeliveryMode.delivery.ratePerKm)}/km',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LinearProgressIndicator()
            else
              ListTile(
                key: const Key('delivery-address'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.location_on_outlined),
                title: Text(_address?.label ?? 'Pilih alamat'),
                subtitle: _address == null
                    ? null
                    : Text(
                        _address!.address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                trailing: TextButton(
                  onPressed: _busy ? null : _choose,
                  child: Text(_address == null ? 'Pilih' : 'Ganti'),
                ),
              ),
            const Divider(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text('Ongkir', style: theme.textTheme.bodyMedium),
                Text(
                  fee == null ? 'Dihitung outlet' : formatRupiah(fee.amount),
                  key: const Key('delivery-fee'),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              fee != null
                  ? '±${formatJarak(fee.distanceKm)} dari outlet · dihitung '
                        '${fee.billedKm} km. Biaya akhir dikonfirmasi outlet.'
                  : (_address != null && _address!.point == null
                        ? 'Tandai titik peta alamat ini agar ongkir bisa '
                              'dihitung. Sementara ongkir dihitung outlet.'
                        : 'Ongkir dihitung outlet saat konfirmasi.'),
              style: theme.textTheme.bodySmall,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const Key('delivery-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 14),
            AppButton(
              label: 'Kirim permintaan antar',
              loading: _busy,
              onPressed: _address == null || _loading ? null : () => _send(fee),
            ),
          ],
        ),
      ),
    );
  }
}
