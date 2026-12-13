import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sparkleen_mobile/core/theme/app_assets.dart';
import 'package:sparkleen_mobile/core/theme/service_icons.dart';
import 'package:sparkleen_mobile/core/widgets/service_artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<String> layers(String name) => ServiceIcons.layersFor(name);

  test('every service icon is bundled', () async {
    for (final asset in ServiceIcons.all) {
      final bytes = await rootBundle.load(asset);
      expect(bytes.lengthInBytes, greaterThan(0), reason: asset);
    }
  });

  test('ironing alone shows only the iron', () {
    expect(layers('Setrika Saja'), [ServiceIcons.setrika]);
    expect(layers('Gosok'), [ServiceIcons.setrika]);
    expect(layers('Setrikaan 3 hari'), [ServiceIcons.setrika]);
    final art = ServiceIcons.resolve(
      name: 'Setrika Saja',
      assetKey: 'setrika_saja',
    );
    expect(art.raster, isNull);
    expect(art.layers, [ServiceIcons.setrika]);
  });

  test('wash plus iron shows a shirt and the iron', () {
    for (final name in [
      'Cuci + Setrika',
      'cuci&setrika',
      'Cuci Gosok Reguler',
      'Laundry Kiloan Setrika',
    ]) {
      expect(layers(name), [
        ServiceIcons.baju,
        ServiceIcons.setrika,
      ], reason: name);
    }
  });

  test('items are shown with the action applied to them', () {
    expect(layers('Cuci Sepatu'), [ServiceIcons.sepatu, ServiceIcons.busa]);
    expect(layers('Setrika Jas'), [ServiceIcons.jas, ServiceIcons.setrika]);
    expect(layers('Bedcover'), [ServiceIcons.selimut]);
    expect(layers('Cuci Bed Cover Jumbo'), [
      ServiceIcons.selimut,
      ServiceIcons.busa,
    ]);
    expect(layers('Karpet per m2'), [ServiceIcons.karpet]);
    expect(layers('Tas & Sepatu'), [ServiceIcons.tas, ServiceIcons.sepatu]);
    expect(layers('Dry Clean'), [ServiceIcons.jas, ServiceIcons.gantungan]);
    expect(layers('Cuci Helm'), [ServiceIcons.helm, ServiceIcons.busa]);
  });

  test('plain wash, dry and fold have their own icons', () {
    expect(layers('Cuci Saja'), [ServiceIcons.mesinCuci]);
    expect(layers('Cuci Lipat'), [ServiceIcons.mesinCuci, ServiceIcons.lipat]);
    expect(layers('Pengering'), [ServiceIcons.jemur]);
  });

  test('words are matched whole, so "jasa" is not a suit', () {
    expect(layers('Jasa Setrika'), [ServiceIcons.setrika]);
    expect(layers('Paket Hemat'), [ServiceIcons.umum]);
    expect(layers(''), [ServiceIcons.umum]);
  });

  test('express and premium add a badge, illustrated services stay', () {
    final kilat = ServiceIcons.resolve(name: 'Cuci Kilat');
    expect(kilat.raster, AppAssets.cuciKering);
    expect(kilat.badge, ServiceIcons.badgeKilat);

    final premium = ServiceIcons.resolve(name: 'Setrika Premium Wangi');
    expect(premium.raster, isNull);
    expect(premium.layers, [ServiceIcons.setrika]);
    expect(premium.badge, ServiceIcons.badgePremium);

    expect(ServiceIcons.resolve(name: 'Cuci + Setrika Kilat').layers, [
      ServiceIcons.bajuSetrika,
    ]);
    expect(ServiceIcons.resolve(name: 'Setrika Jas').layers, [
      ServiceIcons.jas,
      ServiceIcons.setrika,
    ]);

    expect(ServiceIcons.resolve(name: 'Cuci Setrika').badge, isNull);
  });

  testWidgets('a new service renders artwork instead of text only', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ServiceArtwork(
            name: 'Cuci Sepatu Express',
            width: 120,
            height: 84,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Shoe + bubbles is one combined illustration, plus the express badge.
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
  });
}
