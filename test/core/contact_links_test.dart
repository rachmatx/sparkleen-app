import 'package:flutter_test/flutter_test.dart';
import 'package:sparkleen_mobile/core/utils/contact_links.dart';

void main() {
  test('normalizes Indonesian numbers to international digits', () {
    expect(normalizeIndonesianPhone('0812-3456-7890'), '6281234567890');
    expect(normalizeIndonesianPhone('+62 812 3456 7890'), '6281234567890');
    expect(normalizeIndonesianPhone('81234567890'), '6281234567890');
    expect(normalizeIndonesianPhone('6281234567890'), '6281234567890');
    expect(normalizeIndonesianPhone(''), isNull);
    expect(normalizeIndonesianPhone('123'), isNull);
  });

  test('builds WhatsApp, phone and maps links', () {
    expect(
      whatsappUri('0812 3456 7890').toString(),
      'https://wa.me/6281234567890',
    );
    expect(phoneUri('0812 3456 7890').toString(), 'tel:+6281234567890');
    final maps = mapsUri(name: 'Sparkleen', address: 'Jl. Contoh No. 1')!;
    expect(maps.host, 'www.google.com');
    expect(maps.queryParameters['api'], '1');
    expect(maps.queryParameters['query'], 'Sparkleen, Jl. Contoh No. 1');
    expect(mapsUri(name: 'Sparkleen', address: ' '), isNull);
    expect(whatsappUri(''), isNull);
  });
}
