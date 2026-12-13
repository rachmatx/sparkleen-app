Build terbaru dari `main` (termasuk ongkir antar jemput per km dari PR #9 dan tombol "Bayar di Smart Pay" lewat deep link `smartpay://`).

**Instalasi:** unduh `Sparkleen-0.0.9-preview-arm64.apk`. Pasang juga Smart Pay terbaru (release v1.0.0-deeplink di repo smart-pay) supaya pembayaran bisa langsung membuka Smart Pay.

Catatan: APK ditandatangani dengan debug key (belum ada release key). Sertifikatnya berbeda dari preview sebelumnya, jadi kalau Android menolak update, hapus Sparkleen Preview lama lalu instal ulang (catat dulu alamat server yang dipakai, karena sesi & pengaturan lokal ikut terhapus).

Flavor preview, APP_PREVIEW=true (server bisa diatur dari aplikasi), ARM64, versionName 0.0.9.

SHA256: f6461ebbc5de09a8be84e25a3c412fabcc24c8c9cc03f1a1014543623b8c7c13
