import 'app_assets.dart';

/// Vector icons for laundry services, composed automatically from keywords in
/// the service name a cashier types (for example "Setrika Saja" → iron,
/// "Cuci + Setrika" → shirt and iron, "Cuci Sepatu Kilat" → shoe, bubbles and
/// an express badge). Every service gets artwork, never just text.
abstract final class ServiceIcons {
  static const _dir = 'assets/services/svg';

  static const baju = '$_dir/baju.svg';
  static const setrika = '$_dir/setrika.svg';
  static const mesinCuci = '$_dir/mesin_cuci.svg';
  static const jemur = '$_dir/jemur.svg';
  static const gantungan = '$_dir/gantungan.svg';
  static const lipat = '$_dir/lipat.svg';
  static const busa = '$_dir/busa.svg';
  static const sepatu = '$_dir/sepatu.svg';
  static const tas = '$_dir/tas.svg';
  static const karpet = '$_dir/karpet.svg';
  static const boneka = '$_dir/boneka.svg';
  static const selimut = '$_dir/selimut.svg';
  static const gorden = '$_dir/gorden.svg';
  static const jas = '$_dir/jas.svg';
  static const helm = '$_dir/helm.svg';
  static const umum = '$_dir/umum.svg';
  static const kilau = '$_dir/kilau.svg';
  static const badgeKilat = '$_dir/badge_kilat.svg';
  static const badgePremium = '$_dir/badge_premium.svg';

  static const all = [
    baju, setrika, mesinCuci, jemur, gantungan, lipat, busa, sepatu, tas, //
    karpet, boneka, selimut, gorden, jas, helm, umum, kilau, badgeKilat,
    badgePremium,
  ];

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
    return ServiceArt(layers: layersFor(name), badge: badge);
  }

  /// Up to two vector layers: the back one first, the front one second.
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

/// Artwork for one service: either a hand-made raster illustration or a stack
/// of vector layers, plus an optional corner badge (express or premium).
class ServiceArt {
  const ServiceArt({this.raster, this.layers = const [], this.badge});

  final String? raster;
  final List<String> layers;
  final String? badge;
}
