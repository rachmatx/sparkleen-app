import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Membuka aplikasi Smart Pay langsung ke tagihan lewat deep link
/// `smartpay://pay?id=<kode>&from=sparkleen`.
///
/// Smart Pay mengecek tagihan ke server dan tetap meminta PIN/biometrik,
/// jadi link ini hanya membuka tagihan, tidak membayar otomatis.
class SmartPayLauncher {
  const SmartPayLauncher();

  static Uri linkFor(String code) => Uri(
    scheme: 'smartpay',
    host: 'pay',
    queryParameters: {'id': code, 'from': 'sparkleen'},
  );

  /// `false` bila Smart Pay belum terpasang atau link tidak bisa dibuka.
  Future<bool> open(String code) async {
    try {
      return await launchUrl(
        linkFor(code),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}

final smartPayLauncherProvider = Provider<SmartPayLauncher>(
  (ref) => const SmartPayLauncher(),
);
