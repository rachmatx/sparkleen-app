import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sparkleen_mobile/core/utils/contact_links.dart';
import 'package:sparkleen_mobile/features/home/data/outlet_info.dart';
import 'package:sparkleen_mobile/features/home/presentation/widgets/outlet_map_preview.dart';

/// 1x1 transparent PNG so tests never hit the network.
final _blankPng = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84,
  120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78,
  68, 174, 66, 96, 130,
]);

class BlankTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_blankPng);
}

void main() {
  group('OutletInfo coordinates', () {
    test('parses numbers and numeric strings', () {
      final a = OutletInfo.fromJson({'latitude': -6.4, 'longitude': 106.8});
      expect(a.hasCoordinates, isTrue);
      final b = OutletInfo.fromJson({'latitude': '-6.4', 'longitude': '106.8'});
      expect(b.latitude, -6.4);
      expect(b.longitude, 106.8);
    });

    test('ignores missing, invalid and 0,0 coordinates', () {
      expect(OutletInfo.fromJson({}).hasCoordinates, isFalse);
      expect(
        OutletInfo.fromJson({'latitude': 'abc', 'longitude': 106.8})
            .hasCoordinates,
        isFalse,
      );
      expect(
        OutletInfo.fromJson({'latitude': 95, 'longitude': 106.8})
            .hasCoordinates,
        isFalse,
      );
      expect(
        OutletInfo.fromJson({'latitude': 0, 'longitude': 0}).hasCoordinates,
        isFalse,
      );
    });
  });

  test('maps link prefers coordinates over the address', () {
    final uri = mapsUri(
      name: 'Sparkleen',
      address: 'Jl. Contoh',
      latitude: -6.4,
      longitude: 106.8,
    )!;
    expect(uri.queryParameters['query'], '-6.4,106.8');
  });

  testWidgets('map preview shows a pin and opens maps on tap', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mapTileProviderProvider.overrideWithValue(BlankTileProvider()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: OutletMapPreview(
              outlet: const OutletInfo(
                nama: 'Sparkleen',
                noWa: '',
                alamat: 'Jl. Contoh',
                latitude: -6.4,
                longitude: 106.8,
              ),
              onOpen: () => opened++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.text(mapAttribution), findsOneWidget);
    await tester.tap(find.byType(OutletMapPreview));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });
}
