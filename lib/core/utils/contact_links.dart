import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [uri] in another app (WhatsApp, the dialer or a maps app).
/// Returns false when no app on the device can handle it.
typedef ExternalLinkOpener = Future<bool> Function(Uri uri);

final externalLinkOpenerProvider = Provider<ExternalLinkOpener>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  },
);

/// Digits only, in international form for Indonesia (08… becomes 628…).
String? normalizeIndonesianPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('0')) {
    digits = '62${digits.substring(1)}';
  } else if (digits.startsWith('8')) {
    digits = '62$digits';
  }
  return digits.length < 8 ? null : digits;
}

Uri? whatsappUri(String raw) {
  final phone = normalizeIndonesianPhone(raw);
  return phone == null ? null : Uri.https('wa.me', '/$phone');
}

Uri? phoneUri(String raw) {
  final phone = normalizeIndonesianPhone(raw);
  return phone == null ? null : Uri(scheme: 'tel', path: '+$phone');
}

Uri? mapsUri({
  required String name,
  required String address,
  double? latitude,
  double? longitude,
}) {
  if (latitude != null && longitude != null) {
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$latitude,$longitude',
    });
  }
  final query = [name, address].where((part) => part.trim().isNotEmpty);
  if (address.trim().isEmpty) return null;
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query.join(', '),
  });
}
