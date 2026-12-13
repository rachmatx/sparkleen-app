import 'app_assets.dart';

/// Icons for laundry services, composed automatically from keywords in
/// the service name a cashier types (for example "Setrika Saja" → iron,
/// "Cuci + Setrika" → shirt and iron, "Cuci Sepatu Kilat" → shoe, bubbles and
/// an express badge). Every service gets artwork, never just text.
abstract final class ServiceIcons {
  static const _dir = 'assets/services';

  static const baju = '$_dir/service_baju.webp';
  static const setrika = '$_dir/service_setrika.webp';
  static const mesinCuci = '$_dir/service_mesin_cuci.webp';
  static const jemur = '$_dir/service_jemur.webp';
  static const gantungan = '$_dir/service_gantungan.webp';
  static const lipat = '$_dir/service_lipat.webp';
  static const busa = '$_dir/service_busa.webp';
  static const sepatu = '$_dir/service_sepatu.webp';
  static const tas = '$_dir/service_tas.webp';
  static const karpet = '$_dir/service_karpet.webp';
  static const boneka = '$_dir/service_boneka.webp';
  static const selimut = '$_dir/service_selimut.webp';
  static const gorden = '$_dir/service_gorden.webp';
  static const jas = '$_dir/service_jas.webp';
  static const helm = '$_dir/service_helm.webp';
  static const umum = '$_dir/service_umum.webp';

  /// Pairs drawn as one illustration instead of two stacked layers.
  static const bajuSetrika = '$_dir/service_cuci_setrika_combo.webp';
  static const sepatuBusa = '$_dir/service_sepatu_busa_combo.webp';

  static const kilau = '$_dir/svg/kilau.svg';
  static const badgeKilat = '$_dir/svg/badge_kilat.svg';
  static const badgePremium = '$_dir/svg/badge_premium.svg';

  static const all = [
    baju, setrika, mesinCuci, jemur, gantungan, lipat, busa, sepatu, tas, //
    karpet, boneka, selimut, gorden, jas, helm, umum, bajuSetrika,
    sepatuBusa, kilau, badgeKilat, badgePremium,
  ];

  static const _combos = {
    '$baju+$setrika': bajuSetrika,
    '$sepatu+$busa': sepatuBusa,
  };

  /// Items being cleaned. A keyword matches whole words, also with the
  /// suffixes -nya and -an ("sepatunya", "setrikaan"), but never "jasa".
  static const _objects = <String, List<String>>{
    sepatu: ['sepatu', 'sneaker', 'sneakers', 'sendal', 'sandal', 'shoes'],
    tas: ['tas', 'ransel', 'koper', 'dompet', 'bag'],
    karpet: ['karpet', 'permadani', 'keset', 'tikar', 'carpet', 'rug'],
    boneka: ['boneka', 'doll', 'plushie'],
    selimut: [
      'selimut', 'bedcover', 'bed cover', 'sprei', 'seprai', 'seprei', //
      'sarung bantal', 'bantal', 'guling', 'kasur', 'quilt', 'blanket',
    ],
    gorden: ['gorden', 'gordin', 'gordyn', 'tirai', 'hordeng', 'curtain'],
    jas: [
      'jas', 'blazer', 'jaket', 'kebaya', 'gaun', 'beskap', 'toga', //
      'mantel', 'suit', 'jacket',
    ],
    helm: ['helm', 'helmet'],
    lipat: ['handuk', 'towel'],
    baju: [
      'baju', 'pakaian', 'kemeja', 'kaos', 'seragam', 'celana', 'rok', //
      'mukena', 'sajadah', 'batik', 'shirt',
    ],
  };

  static const _cuci = ['cuci', 'laundry', 'wash', 'basuh', 'kiloan'];
  static const _setrika = ['setrika', 'gosok', 'strika', 'iron'];
  static const _kering = ['kering', 'pengering', 'dryer', 'jemur'];
  static const _dryClean = ['dry clean', 'dryclean', 'drycleaning'];
  static const _lipat = ['lipat', 'fold'];
  static const _kilat = [
    'kilat', 'express', 'ekspres', 'expres', 'cepat', 'same day', //
    'sameday',
  ];
  static const _premium = [
    'premium',
    'vip',
    'eksklusif',
    'exclusive',
    'wangi',
    'parfum',
    'deluxe',
  ];

  /// Resolves what a service tile should show.
  static ServiceArt resolve({required String name, String? assetKey}) {
    final raster = AppAssets.serviceArtwork(name: name, assetKey: assetKey);
    final badge = _badgeFor(_normalize(name));
    if (raster != null) return ServiceArt(raster: raster, badge: badge);
    final layers = layersFor(name);
    final combo = layers.length == 2 ? _combos[layers.join('+')] : null;
    return ServiceArt(layers: combo == null ? layers : [combo], badge: badge);
  }

  /// Up to two layers: the back one first, the front one second.
  static List<String> layersFor(String name) {
    final text = _normalize(name);
    if (text.isEmpty) return const [umum];

    final objects = <(int, String)>[];
    _objects.forEach((icon, words) {
      final at = _firstMatch(text, words);
      if (at != null) objects.add((at, icon));
    });
    objects.sort((a, b) => a.$1.compareTo(b.$1));
    final objectIcons = [for (final o in objects) o.$2];

    final cuci = _firstMatch(text, _cuci) != null;
    final setrikaHit = _firstMatch(text, _setrika) != null;
    final dryClean = _firstMatch(text, _dryClean) != null;
    final kering = _firstMatch(text, _kering) != null;
    final lipatHit = _firstMatch(text, _lipat) != null;

    // Tool shown in front of an item, strongest action first.
    final String? tool = setrikaHit
        ? setrika
        : dryClean
        ? gantungan
        : cuci
        ? busa
        : kering
        ? jemur
        : lipatHit
        ? lipat
        : null;

    if (objectIcons.isNotEmpty) {
      final item = objectIcons.first;
      if (tool == null) return objectIcons.take(2).toList();
      if (item == tool) return [item];
      return [item, tool];
    }

    if (dryClean) return const [jas, gantungan];
    if (cuci) {
      if (setrikaHit) return const [baju, setrika];
      if (lipatHit) return const [mesinCuci, lipat];
      if (kering) return const [mesinCuci, jemur];
      return const [mesinCuci];
    }
    if (setrikaHit) return lipatHit ? const [lipat, setrika] : const [setrika];
    if (kering) return const [jemur];
    if (lipatHit) return const [lipat];
    return const [umum];
  }

  static String? _badgeFor(String text) {
    if (_firstMatch(text, _kilat) != null) return badgeKilat;
    if (_firstMatch(text, _premium) != null) return badgePremium;
    return null;
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// Index of the earliest whole-word match of any of [words], or null.
  static int? _firstMatch(String text, List<String> words) {
    int? best;
    for (final word in words) {
      final match = RegExp('(?:^| )${RegExp.escape(word)}(?:nya|an)?(?= |\$)')
          .firstMatch(text);
      if (match != null && (best == null || match.start < best)) {
        best = match.start;
      }
    }
    return best;
  }
}

/// Artwork for one service: either a catalogue illustration or a stack of
/// icon layers, plus an optional corner badge (express or premium).
class ServiceArt {
  const ServiceArt({this.raster, this.layers = const [], this.badge});

  final String? raster;
  final List<String> layers;
  final String? badge;
}
