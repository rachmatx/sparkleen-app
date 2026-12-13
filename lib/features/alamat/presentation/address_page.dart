import 'dart:async';

import '../../../core/theme/app_icons.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/map/geo_point.dart';
import '../../../core/map/map_tiles.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/swipe_navigation.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../auth/application/auth_controller.dart';
import '../application/address_controller.dart';
import '../data/address_repository.dart';
import '../data/landmark_location.dart';
import 'location_picker_page.dart';

class AddressPage extends ConsumerStatefulWidget {
  const AddressPage({super.key, this.select = false});
  final bool select;
  @override
  ConsumerState<AddressPage> createState() => _AddressPageState();
}

class _AddressPageState extends ConsumerState<AddressPage> {
  bool _busy = false;
  Future<void> _edit([CustomerAddress? address]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddressEditPage(initial: address)),
    );
  }

  Future<void> _act(CustomerAddress address, String action) async {
    if (_busy) return;
    if (action == 'edit') {
      await _edit(address);
      return;
    }
    if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hapus alamat?'),
          content: Text(
            'Alamat “${address.label}” akan dihapus. Penjemputan yang sudah diajukan tetap memakai alamat semula.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'Hapus',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final revision = ref.read(customerSessionRevisionProvider);
    setState(() => _busy = true);
    try {
      final repo = ref.read(addressRepositoryProvider);
      if (action == 'delete') {
        await repo.delete(address.id);
      } else {
        await repo.primary(address.id);
      }
      if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
        return;
      }
      await ref.read(addressesProvider.notifier).refresh();
      // The write already committed; profile refresh failure must not invite a duplicate write.
      try {
        await ref.read(authControllerProvider.notifier).refreshMe();
      } catch (_) {}
    } catch (e) {
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'Alamat belum dapat diperbarui.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.select ? 'Pilih alamat' : 'Alamat saya'),
          actions: [
            IconButton(
              tooltip: 'Tambah alamat',
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(AppIcons.add_rounded),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: AsyncValueView<AddressList>(
            value: ref.watch(addressesProvider),
            onRetry: () => ref.read(addressesProvider.notifier).refresh(),
            builder: (context, result) => RefreshIndicator(
              onRefresh: () => ref.read(addressesProvider.notifier).refresh(),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: result.items.isEmpty
                    ? 1
                    : result.items.length +
                          (result.page < result.lastPage ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (result.items.isEmpty) {
                    return AppCard(
                      child: Column(
                        children: [
                          const Icon(AppIcons.location_on_outlined, size: 30),
                          const SizedBox(height: 12),
                          Text(
                            'Belum ada alamat',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => _edit(),
                            child: const Text('Tambah alamat'),
                          ),
                        ],
                      ),
                    );
                  }
                  if (index == result.items.length) {
                    return TextButton(
                      onPressed: () async {
                        try {
                          await ref.read(addressesProvider.notifier).loadMore();
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Alamat berikutnya belum dapat dimuat.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Lihat alamat lainnya'),
                    );
                  }
                  final a = result.items[index];
                  final card = AppCard(
                    onTap: _busy
                        ? null
                        : () {
                            if (widget.select) {
                              Navigator.pop(context, a);
                            } else {
                              _edit(a);
                            }
                          },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          AppIcons.location_on_outlined,
                          color: theme.colorScheme.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    a.label,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  if (a.isDefault)
                                    Text(
                                      'Utama',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                          ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(a.address),
                              if (a.landmark.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  a.landmark,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                              const SizedBox(height: 6),
                              _PinStatus(pinned: a.point != null),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Kelola ${a.label}',
                          icon: const Icon(AppIcons.more_horiz),
                          enabled: !_busy,
                          onSelected: (v) => _act(a, v),
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Ubah'),
                            ),
                            if (!a.isDefault)
                              const PopupMenuItem(
                                value: 'primary',
                                child: Text('Jadikan utama'),
                              ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                  if (widget.select) return card;
                  return _SwipeAddress(
                    address: a,
                    enabled: !_busy,
                    onAction: (action) => _act(a, action),
                    child: card,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AddressEditPage extends ConsumerStatefulWidget {
  const AddressEditPage({super.key, this.initial});
  final CustomerAddress? initial;
  @override
  ConsumerState<AddressEditPage> createState() => _AddressEditPageState();
}

class _AddressEditPageState extends ConsumerState<AddressEditPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _label, _address, _landmark;
  late bool _primary;
  GeoPoint? _point;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.initial?.label ?? '');
    _address = TextEditingController(text: widget.initial?.address ?? '');
    _landmark = TextEditingController(text: widget.initial?.landmark ?? '');
    _primary = widget.initial?.isDefault ?? false;
    _point = widget.initial?.point;
  }

  Future<void> _pickLocation() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await Navigator.of(context).push<GeoPoint>(
      MaterialPageRoute(builder: (_) => LocationPickerPage(initial: _point)),
    );
    if (picked != null && mounted) {
      setState(() => _point = picked);
      // Re-check the landmark: a pin leaves less room for text.
      _form.currentState?.validate();
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_saving || !_form.currentState!.validate()) return;
    final revision = ref.read(customerSessionRevisionProvider);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(addressRepositoryProvider)
          .save(
            id: widget.initial?.id,
            label: _label.text.trim(),
            address: _address.text.trim(),
            landmark: _landmark.text.trim(),
            isDefault: _primary,
            point: _point,
          );
      if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
        return;
      }
      await ref.read(addressesProvider.notifier).refresh();
      try {
        await ref.read(authControllerProvider.notifier).refreshMe();
      } catch (_) {}
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : 'Alamat belum tersimpan. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppBackdrop(
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Tambah alamat' : 'Ubah alamat'),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _form,
          // Not lazy: every field must exist for Form.validate().
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextFormField(
                        controller: _label,
                        enabled: !_saving,
                        maxLength: 40,
                        decoration: const InputDecoration(
                          labelText: 'Label',
                          hintText: 'Rumah, kos, atau kantor',
                          counterText: '',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Isi label alamat.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AppTextFormField(
                        controller: _address,
                        enabled: !_saving,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 1000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Alamat lengkap',
                          hintText: 'Jalan, nomor rumah, RT/RW, dan kecamatan',
                          counterText: '',
                        ),
                        validator: (v) => (v ?? '').trim().length < 10
                            ? 'Alamat minimal 10 karakter.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AppTextFormField(
                        controller: _landmark,
                        enabled: !_saving,
                        maxLength: 255,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Patokan (opsional)',
                          hintText: 'Contoh: pagar biru, sebelah minimarket',
                          counterText: '',
                        ),
                        validator: (v) {
                          final max = LandmarkLocation.maxTextLength(
                            withPin: _point != null,
                          );
                          return (v ?? '').trim().length > max
                              ? 'Patokan maksimal $max karakter.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _LocationField(
                        point: _point,
                        enabled: !_saving,
                        onPick: _pickLocation,
                        onClear: () => setState(() => _point = null),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Alamat utama'),
                        value: _primary,
                        onChanged: _saving || widget.initial?.isDefault == true
                            ? null
                            : (v) => setState(() => _primary = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Menyimpan…' : 'Simpan alamat'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PinStatus extends StatelessWidget {
  const _PinStatus({required this.pinned});
  final bool pinned;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = pinned
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(
          pinned ? AppIcons.map_trifold : AppIcons.map_pin_plus,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            pinned ? 'Titik peta tersimpan' : 'Belum ada titik peta',
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _LocationField extends StatelessWidget {
  const _LocationField({
    required this.point,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });
  final GeoPoint? point;
  final bool enabled;
  final VoidCallback onPick, onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = point;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Titik lokasi (opsional)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          'Tandai rumahmu di peta agar kurir lebih mudah menemukannya '
          'saat menjemput dan mengantar cucian.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (p == null)
          OutlinedButton.icon(
            key: const Key('pick-location'),
            onPressed: enabled ? onPick : null,
            icon: const Icon(AppIcons.map_pin_plus, size: 20),
            label: const Text('Tandai di peta'),
          )
        else ...[
          Semantics(
            button: true,
            label: 'Ubah titik lokasi',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 150,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: FlutterMap(
                          key: ValueKey(p),
                          options: MapOptions(
                            initialCenter: p.latLng,
                            initialZoom: 17,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.none,
                            ),
                          ),
                          children: const [AppMapTiles()],
                        ),
                      ),
                    ),
                    const IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 32),
                          child: AppMapPin(size: 36),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: enabled ? onPick : null),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                AppIcons.check_circle_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Titik tersimpan · ${p.coordinates}',
                  key: const Key('pinned-coordinates'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              TextButton(
                key: const Key('change-location'),
                onPressed: enabled ? onPick : null,
                child: const Text('Ubah'),
              ),
              IconButton(
                key: const Key('clear-location'),
                tooltip: 'Hapus titik',
                onPressed: enabled ? onClear : null,
                icon: const Icon(AppIcons.close, size: 20),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Geser kanan = jadikan alamat utama, geser kiri = hapus (tetap lewat dialog
/// konfirmasi). Menu titik tiga tetap ada untuk yang tidak suka menggeser.
class _SwipeAddress extends StatelessWidget {
  const _SwipeAddress({
    required this.address,
    required this.enabled,
    required this.onAction,
    required this.child,
  });

  final CustomerAddress address;
  final bool enabled;
  final Future<void> Function(String action) onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canPrimary = !address.isDefault;
    return Dismissible(
      key: ValueKey('address-swipe-${address.id}'),
      direction: !enabled
          ? DismissDirection.none
          : canPrimary
          ? DismissDirection.horizontal
          : DismissDirection.endToStart,
      dismissThresholds: const {
        DismissDirection.startToEnd: .3,
        DismissDirection.endToStart: .3,
      },
      confirmDismiss: (direction) async {
        unawaited(HapticFeedback.lightImpact());
        // Kartu selalu kembali; daftar dimuat ulang setelah aksi berhasil.
        unawaited(
          onAction(
            direction == DismissDirection.startToEnd ? 'primary' : 'delete',
          ),
        );
        return false;
      },
      background: SwipeActionBackground(
        icon: AppIcons.star_border_rounded,
        label: 'Jadikan utama',
        color: colors.primary,
        foreground: colors.onPrimary,
      ),
      secondaryBackground: SwipeActionBackground(
        icon: AppIcons.delete_outline,
        label: 'Hapus',
        color: colors.error,
        foreground: colors.onError,
        alignEnd: true,
      ),
      child: child,
    );
  }
}
