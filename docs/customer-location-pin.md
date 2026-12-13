# Titik lokasi pelanggan (pin peta)

Pelanggan dapat menandai titik rumahnya di peta pada **Profil → Alamat penjemputan → Tambah/Ubah alamat**, agar kurir mudah menemukan lokasi saat menjemput dan mengantar cucian. Titik bersifat opsional; alamat lama tetap berlaku.

## Alur di aplikasi

- Form alamat memiliki bagian **Titik lokasi (opsional)**. Tombol **Tandai di peta** membuka peta layar penuh dengan pin tetap di tengah; pelanggan menggeser peta lalu menekan **Pakai titik ini**.
- Tanpa titik tersimpan, peta mencoba membaca GPS saat dibuka. Tombol **Lokasi saya** meminta izin lokasi Android. Jika izin ditolak permanen, snackbar menawarkan **Pengaturan**; peta tetap bisa digeser manual.
- Titik tersimpan tampil sebagai pratinjau peta kecil dengan aksi **Ubah** dan **Hapus titik**.
- Daftar alamat menandai **Titik peta tersimpan** / **Belum ada titik peta**.
- Form jemput mengajak menandai titik bila alamat terpilih belum punya titik.
- Peta memakai OpenStreetMap (`flutter_map`). Server tile dapat diganti: `--dart-define=MAP_TILE_URL=https://.../{z}/{x}/{y}.png`. Titik awal bila GPS tidak tersedia: `--dart-define=MAP_DEFAULT_CENTER=-6.2,106.8` (default Monas, Jakarta). Untuk rilis dengan banyak pengguna, gunakan penyedia tile sendiri/berbayar sesuai kebijakan tile OSM.

## Penyimpanan sementara (backend lama)

Backend saat ini belum memiliki kolom koordinat pada `tb_alamat_pelanggan`. Karena itu aplikasi:

1. Menambahkan tautan ke `patokan`, misalnya `Pagar biru · Peta: https://maps.google.com/?q=-6.402484,106.794243`. Server sudah menyalin `patokan` ke setiap permintaan jemput, jadi kasir/kurir dapat langsung membuka tautan tersebut.
2. Mengirim `latitude` dan `longitude` pada `POST /alamat` dan `PATCH /alamat/{id}` (diabaikan backend lama; `null` saat titik dihapus).

Saat membaca, aplikasi memisahkan tautan dari teks patokan dan memakai `latitude`/`longitude` dari respons bila ada. Batas `patokan` 255 karakter tetap dipatuhi: teks pelanggan dibatasi 197 karakter bila ada titik.

## Perubahan backend yang disarankan (Sparkleen Laundry)

1. Migration: tambah `latitude DECIMAL(9,6) NULL` dan `longitude DECIMAL(9,6) NULL` pada `tb_alamat_pelanggan` serta kolom snapshot yang sama pada tabel permintaan jemput.
2. Validasi `POST/PATCH /alamat`: keduanya opsional, harus diisi berpasangan, `latitude` −90..90, `longitude` −180..180; `null` menghapus titik.
3. Kembalikan `latitude`/`longitude` di objek alamat, dan salin ke permintaan jemput bersama `alamat`/`patokan` (sertakan di objek permintaan).
4. Aplikasi kasir/kurir: tombol **Buka di Google Maps** (`https://maps.google.com/?q=lat,lng`) pada rincian permintaan jemput dan pengantaran.
5. Opsional setelah kolom tersedia: migrasi data yang mem-parse tautan `Peta: https://maps.google.com/?q=…` di `patokan` ke kolom baru. Aplikasi tetap membaca kedua format, jadi urutan rilis aman.

## Verifikasi

- `flutter analyze` bersih (selain info deprecation `material.dart` dari Flutter 3.50).
- `flutter test`: semua tes lulus, termasuk `test/features/address_location_test.dart` (codec patokan, pilih via GPS, hapus titik, izin ditolak, lebar 320 dp terang/gelap) dan petunjuk titik di form jemput.
- Tangkapan layar: `flutter test tool/capture_location_pin_test.dart --dart-define=UI_AUDIT_OUTPUT=<folder>` (tile dimatikan; latar peta berupa grid offline).
