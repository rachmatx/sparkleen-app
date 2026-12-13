# APK Sparkleen + Smart Pay (13 Des 2026)

Dibangun dari `main` sparkleen-app (dbbdd03, termasuk ongkir per km PR #9) dan `main` smart-pay (2a3df8f, deep link `smartpay://pay`).

| File | Isi |
| --- | --- |
| Sparkleen-0.0.9-preview-arm64.apk | Sparkleen, flavor preview, APP_PREVIEW=true (server diatur dari aplikasi) |
| SmartPay-1.0.0-arm64.apk | Smart Pay dengan deep link dari Sparkleen |

Pasang keduanya. Keduanya ditandatangani debug key (belum ada release key), sertifikat beda dari preview lama: kalau update ditolak, hapus versi lama lalu instal ulang. Hash ada di SHA256SUMS.txt.
