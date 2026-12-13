import '../../alamat/application/address_controller.dart';
import '../../alamat/data/address_repository.dart';
import '../../alamat/presentation/address_page.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_artwork.dart';
import '../../../core/widgets/service_artwork.dart';
import '../../../core/theme/app_assets.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/delivery/delivery_fee.dart';
import '../../../core/map/geo_point.dart';
import '../../../core/providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../home/application/home_providers.dart';
import '../../home/data/layanan.dart';
import '../../home/data/outlet_info.dart';
import '../application/pickup_controller.dart';

class PickupFormPage extends ConsumerStatefulWidget {
  const PickupFormPage({super.key, this.initialServiceId});

  /// Layanan yang langsung terpilih, mis. saat dibuka dari kartu layanan.
  final int? initialServiceId;
  @override
  ConsumerState<PickupFormPage> createState() => _PickupFormPageState();
}

class _PickupFormPageState extends ConsumerState<PickupFormPage> {
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _note = TextEditingController();
  late final TextEditingController _address;
  CustomerAddress? _selectedAddress;
  bool _loadingAddress = true;
  String? _addressError;
  late int? _serviceId = widget.initialServiceId;
  DateTime _date = jakartaCalendarDate(daysAfter: 1);
  String _slot = 'siang';
  DeliveryMode _mode = DeliveryMode.pickup;
  bool _busy = false;
  ApiException? _error;
  @override
  void initState() {
    super.initState();
    _address = TextEditingController();
    _loadDefault();
  }

  Future<void> _loadDefault() async {
    final revision = ref.read(customerSessionRevisionProvider);
    try {
      final result = await ref.read(addressRepositoryProvider).list();
      if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
        return;
      }
      final defaults = result.items.where((a) => a.isDefault);
      setState(() {
        _selectedAddress = defaults.isEmpty
            ? (result.items.isEmpty ? null : result.items.first)
            : defaults.first;
        _address.text = _selectedAddress?.address ?? '';
        _addressError = null;
      });
    } catch (_) {
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        setState(() => _addressError = 'Alamat belum dapat dimuat.');
      }
    } finally {
      if (mounted) setState(() => _loadingAddress = false);
    }
  }

  Future<void> _chooseAddress() async {
    final revision = ref.read(customerSessionRevisionProvider);
    final chosen = await Navigator.of(context).push<CustomerAddress>(
      MaterialPageRoute(builder: (_) => const AddressPage(select: true)),
    );
    if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
      return;
    }
    if (chosen != null) {
      setState(() {
        _selectedAddress = chosen;
        _address.text = chosen.address;
        _addressError = null;
        _error = null;
      });
    } else if (_selectedAddress != null) {
      try {
        final updated = await ref
            .read(addressRepositoryProvider)
            .get(_selectedAddress!.id);
        if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
          setState(() {
            _selectedAddress = updated;
            _address.text = updated.address;
          });
        }
      } on ApiException catch (e) {
        if (mounted &&
            revision == ref.read(customerSessionRevisionProvider) &&
            e.statusCode == 404) {
          setState(() {
            _selectedAddress = null;
            _address.clear();
          });
        }
      }
    }
  }

  Future<void> _addPin() async {
    final current = _selectedAddress;
    if (current == null) return;
    final revision = ref.read(customerSessionRevisionProvider);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddressEditPage(initial: current)),
    );
    if (saved != true ||
        !mounted ||
        revision != ref.read(customerSessionRevisionProvider)) {
      return;
    }
    try {
      final updated = await ref.read(addressRepositoryProvider).get(current.id);
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        setState(() {
          _selectedAddress = updated;
          _address.text = updated.address;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _weight.dispose();
    _note.dispose();
    _address.dispose();
    super.dispose();
  }

  void _changed() => setState(() => _error = null);

  DeliveryFee? _deliveryFee(OutletInfo? outlet) => DeliveryFee.estimate(
    mode: _mode,
    outlet: outlet != null && outlet.hasCoordinates
        ? GeoPoint(outlet.latitude!, outlet.longitude!)
        : null,
    customer: _selectedAddress?.point,
  );
  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_form.currentState!.validate() ||
        _busy ||
        _loadingAddress ||
        _selectedAddress == null) {
      return;
    }
    final revision = ref.read(customerSessionRevisionProvider);
    final fee = _deliveryFee(ref.read(outletProvider).value);
    final userNote = _note.text.trim();
    final note = [
      deliveryNoteTag(_mode, fee),
      ?userNote.isEmpty ? null : userNote,
    ].join(' ');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(pickupRepositoryProvider)
          .create(
            serviceId: _serviceId!,
            weight: double.parse(_weight.text.replaceAll(',', '.')),
            address: _address.text.trim(),
            addressId: _selectedAddress!.id,
            date: DateFormat('yyyy-MM-dd').format(_date),
            slot: _slot,
            note: note,
            deliveryMode: _mode,
            fee: fee,
          );
      if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
        return;
      }
      ref.invalidate(pickupControllerProvider);
      ref.invalidate(statusBerandaProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Permintaan jemput terkirim. Tunggu konfirmasi outlet.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted || revision != ref.read(customerSessionRevisionProvider)) {
        return;
      }
      setState(() => _error = error);
      _form.currentState?.validate();
      if (error.code == 'ACTIVE_REQUEST_EXISTS') {
        ref.invalidate(pickupControllerProvider);
      }
    } catch (_) {
      if (mounted && revision == ref.read(customerSessionRevisionProvider)) {
        setState(
          () => _error = const ApiException(
            code: 'UNKNOWN',
            message: 'Permintaan belum terkirim. Silakan coba lagi.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _slots = [
    ('pagi', 'Pagi', '08.00'),
    ('siang', 'Siang', '12.00'),
    ('sore', 'Sore', '15.00'),
  ];

  static String _dateChipLabel(DateTime day, DateTime today) {
    final diff = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return switch (diff) {
      0 => 'Hari ini',
      1 => 'Besok',
      _ => DateFormat('EEE, d MMM', 'id_ID').format(day),
    };
  }

  void _setDate(DateTime day) => setState(() {
    _date = day;
    _error = null;
  });

  Future<void> _chooseDate() async {
    final today = jakartaCalendarDate();
    final chosen = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 30)),
      helpText: 'Pilih tanggal jemput',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (chosen != null && mounted) _setDate(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final services = ref.watch(layananProvider);
    final items = services.value ?? <Layanan>[];
    final matching = items.where((item) => item.id == _serviceId);
    final chosen = matching.isEmpty ? null : matching.first;
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));
    final estimate =
        chosen != null &&
            weight != null &&
            weight.isFinite &&
            weight >= .1 &&
            weight <= 100
        ? (chosen.hargaPerKg * weight).round()
        : null;
    final outlet = ref.watch(outletProvider);
    final fee = _deliveryFee(outlet.value);
    final total = estimate == null ? null : estimate + (fee?.amount ?? 0);
    final String feeHint;
    if (fee != null) {
      feeHint =
          '±${formatJarak(fee.distanceKm)} dari outlet · dihitung ${fee.billedKm} km × '
          '${formatRupiah(_mode.ratePerKm)}';
    } else if (outlet.isLoading) {
      feeHint = 'Menghitung jarak dari outlet…';
    } else if (_selectedAddress != null && _selectedAddress!.point == null) {
      feeHint =
          'Tandai titik peta alamatmu agar ongkir bisa dihitung. '
          'Sementara ongkir dihitung outlet.';
    } else {
      feeHint = 'Ongkir dihitung outlet saat konfirmasi.';
    }
    final modeField = Column(
      key: const Key('pickup-delivery-mode'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('Kurir', style: theme.textTheme.labelLarge),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in const [
              DeliveryMode.pickup,
              DeliveryMode.pickupAndDelivery,
            ])
              ChoiceChip(
                key: Key('pickup-mode-${mode.apiValue}'),
                label: Text(
                  '${mode.label} · ${formatRupiah(mode.ratePerKm)}/km',
                ),
                selected: _mode == mode,
                showCheckmark: false,
                onSelected: _busy
                    ? null
                    : (_) => setState(() {
                        _mode = mode;
                        _error = null;
                      }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 2,
          children: [
            Text('Ongkir', style: theme.textTheme.bodyMedium),
            Text(
              fee == null ? 'Dihitung outlet' : formatRupiah(fee.amount),
              key: const Key('pickup-delivery-fee'),
              style: theme.textTheme.titleSmall,
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          feeHint,
          key: const Key('pickup-delivery-hint'),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: theme.textTheme.labelLarge),
    );
    final today = jakartaCalendarDate();
    final quickDates = List.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day + i),
    );
    final customDate = !quickDates.contains(_date);
    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label('Tanggal jemput'),
        SingleChildScrollView(
          key: const Key('pickup-date-chips'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final day in quickDates)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_dateChipLabel(day, today)),
                    selected: day == _date,
                    showCheckmark: false,
                    onSelected: _busy ? null : (_) => _setDate(day),
                  ),
                ),
              ChoiceChip(
                avatar: const Icon(AppIcons.calendar_today_outlined, size: 16),
                label: Text(
                  customDate ? _dateChipLabel(_date, today) : 'Lainnya',
                ),
                selected: customDate,
                showCheckmark: false,
                tooltip: 'Pilih tanggal lain',
                onSelected: _busy ? null : (_) => _chooseDate(),
              ),
            ],
          ),
        ),
        if (_error?.fieldError('tgl_jemput') case final String error)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
    final slotField = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label('Slot waktu'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, name, time) in _slots)
              ChoiceChip(
                key: Key('pickup-slot-$value'),
                label: Text('$name · $time'),
                selected: _slot == value,
                showCheckmark: false,
                onSelected: _busy
                    ? null
                    : (_) => setState(() {
                        _slot = value;
                        _error = null;
                      }),
              ),
          ],
        ),
        if (_error?.fieldError('slot_jemput') case final String error)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
    final slotName = _slots
        .firstWhere((slot) => slot.$1 == _slot, orElse: () => _slots[1])
        .$2;
    final summary = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: AppCard(
          key: const Key('pickup-summary'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 2,
                children: [
                  Text('Perkiraan biaya', style: theme.textTheme.bodySmall),
                  Text(
                    total == null ? 'Belum dihitung' : formatRupiah(total),
                    key: const Key('pickup-estimate'),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              if (estimate != null)
                Text(
                  fee == null
                      ? 'Cucian ${formatRupiah(estimate)} · ongkir dihitung outlet'
                      : 'Cucian ${formatRupiah(estimate)} + ongkir '
                            '${formatRupiah(fee.amount)}',
                  key: const Key('pickup-cost-breakdown'),
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 2),
              Text(
                '${_dateChipLabel(_date, today)} · $slotName · '
                'harga akhir ikut berat aktual',
                key: const Key('pickup-schedule-summary'),
                style: theme.textTheme.bodySmall,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!.message,
                    key: const Key('pickup-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Kirim permintaan jemput',
                loading: _busy,
                onPressed: services.hasValue && items.isNotEmpty
                    ? _submit
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
    return AppBackdrop(
      child: Scaffold(
        appBar: AppBar(title: const Text('Ajukan penjemputan')),
        bottomNavigationBar: summary,
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pilih jadwal yang cocok untukmu.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 22),
                Text('Cucianmu', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            label('Layanan'),
                            AsyncValueView<List<Layanan>>(
                              value: services,
                              onRetry: () => ref.invalidate(layananProvider),
                              isEmpty: (items) => items.isEmpty,
                              emptyBuilder: (_) => const Text(
                                'Layanan belum tersedia. Coba lagi nanti.',
                              ),
                              builder: (context, items) =>
                                  DropdownButtonFormField<int>(
                                    style: theme.textTheme.bodyMedium,
                                    key: ValueKey(
                                      'pickup-services-${items.map((item) => item.id).join('-')}',
                                    ),
                                    initialValue:
                                        items.any(
                                          (item) => item.id == _serviceId,
                                        )
                                        ? _serviceId
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      hintText: 'Pilih layanan',
                                    ),
                                    items: items
                                        .map(
                                          (item) => DropdownMenuItem(
                                            value: item.id,
                                            child: Text(
                                              item.nama,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: _busy
                                        ? null
                                        : (value) => setState(() {
                                            _serviceId = value;
                                            _error = null;
                                          }),
                                    validator: (value) =>
                                        _error?.fieldError('id_layanan') ??
                                        (value == null
                                            ? 'Pilih layanan.'
                                            : null),
                                  ),
                            ),
                            if (chosen != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${formatRupiah(chosen.hargaPerKg)} per kg · Estimasi ${chosen.estimasiHari} hari',
                                  key: const Key('pickup-service-price'),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            const SizedBox(height: 14),
                            AppTextFormField(
                              key: const Key('pickup-weight'),
                              controller: _weight,
                              enabled: !_busy,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9,.]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Perkiraan berat',
                                suffixText: 'kg',
                                helperText: '0,1–100 kg',
                              ),
                              onChanged: (_) => _changed(),
                              validator: (value) {
                                final number = double.tryParse(
                                  (value ?? '').replaceAll(',', '.'),
                                );
                                return _error?.fieldError('berat_perkiraan') ??
                                    (number == null ||
                                            !number.isFinite ||
                                            number < .1 ||
                                            number > 100
                                        ? 'Masukkan berat 0,1–100 kg.'
                                        : null);
                              },
                            ),
                          ],
                        ),
                      ),
                      if (MediaQuery.sizeOf(context).width >= 370 &&
                          MediaQuery.textScalerOf(context).scale(14) <= 17) ...[
                        const SizedBox(width: 8),
                        if (chosen == null)
                          const AppArtwork(
                            asset: AppAssets.cuciSetrika,
                            width: 100,
                            height: 100,
                          )
                        else
                          ServiceArtwork(
                            name: chosen.nama,
                            assetKey: chosen.assetKey,
                            width: 100,
                            height: 100,
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text('Lokasi & jadwal', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextFormField(
                        key: const Key('pickup-address'),
                        controller: _address,
                        enabled: !_busy && !_loadingAddress,
                        readOnly: true,
                        onTap: _chooseAddress,
                        maxLines: 4,
                        minLines: 1,
                        decoration: InputDecoration(
                          labelText: _loadingAddress
                              ? 'Memuat alamat…'
                              : (_selectedAddress?.label ?? 'Alamat jemput'),
                          hintText: 'Pilih alamat',
                          suffixIcon: IconButton(
                            tooltip: 'Pilih alamat',
                            onPressed: _busy || _loadingAddress
                                ? null
                                : _chooseAddress,
                            icon: const Icon(AppIcons.location_on_outlined),
                          ),
                        ),
                        validator: (_) =>
                            _error?.fieldError('id_alamat') ??
                            _error?.fieldError('alamat_jemput') ??
                            (_selectedAddress == null
                                ? 'Pilih atau tambahkan alamat jemput.'
                                : null),
                      ),
                      if (_selectedAddress?.landmark.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _selectedAddress!.landmark,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      if (_selectedAddress != null &&
                          _selectedAddress!.point == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Icon(
                                AppIcons.map_pin_plus,
                                size: 18,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Belum ada titik peta. Tandai agar kurir '
                                  'lebih mudah menemukanmu.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              TextButton(
                                key: const Key('pickup-add-pin'),
                                onPressed: _busy ? null : _addPin,
                                child: const Text('Tandai'),
                              ),
                            ],
                          ),
                        ),
                      if (_addressError != null)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _addressError!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _loadDefault,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 14),
                      modeField,
                      const SizedBox(height: 14),
                      dateField,
                      const SizedBox(height: 14),
                      slotField,
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            AppIcons.info_outline,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'WIB · Waktu dikonfirmasi outlet.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: AppTextFormField(
                    key: const Key('pickup-note'),
                    controller: _note,
                    enabled: !_busy,
                    // The rest of the 255 characters carries the courier tag.
                    maxLength: 255 - deliveryNoteTagMaxLength,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      hintText: 'Petunjuk lokasi atau detail cucian',
                    ),
                    onChanged: (_) => _changed(),
                    validator: (_) => _error?.fieldError('catatan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
