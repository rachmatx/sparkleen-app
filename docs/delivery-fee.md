# Ongkir antar jemput per km

Status Desember 2026: aplikasi menampilkan **perkiraan** ongkir dan mengirim pilihan kurir. Backend CodeIgniter belum menyimpan atau menghitungnya; spesifikasi di bawah untuk backend agar ongkir resmi dihitung server.

## Tarif

| `jenis_antar` | Label | Tarif |
|---|---|---|
| `jemput` | Jemput saja | Rp2.000/km |
| `jemput_antar` | Jemput + antar | Rp3.000/km |
| `antar` | Antar saja (cucian dibawa sendiri ke outlet) | Rp2.000/km |

- Jarak = garis lurus (haversine/Vincenty, WGS84) dari koordinat outlet (`outlet.latitude`/`outlet.longitude`) ke titik alamat pelanggan.
- Dibulatkan **ke bawah per km** (permintaan Rachmat, agar tidak membebani pelanggan), **minimal 1 km**. Contoh 2,8 km jemput + antar = 2 × Rp3.000 = Rp6.000; 0,6 km = 1 km.
- Jika koordinat outlet atau alamat tidak ada: `jarak_km` dan `ongkir` `null`; kasir menentukan ongkir saat konfirmasi.
- Titik alamat: kolom `latitude`/`longitude` jika sudah ada, jika belum dari tautan `· Peta: https://maps.google.com/?q=lat,lng` di `patokan` (lihat `docs/customer-location-pin.md`).
- Implementasi app: `lib/core/delivery/delivery_fee.dart`. Server sebaiknya memakai rumus yang sama agar angka di app cocok.

## POST /permintaan (tambahan)

Body tambahan dari app:

| Field | Tipe | Keterangan |
|---|---|---|
| `jenis_antar` | string | `jemput` (default) \| `jemput_antar` |
| `jarak_km` | number \| absen | perkiraan app, 2 desimal. Hanya untuk log; server menghitung ulang |
| `ongkir` | int \| absen | perkiraan app. Hanya untuk log; server menghitung ulang |

Server menyimpan `jenis_antar`, `jarak_km`, `ongkir` di `tb_permintaan_jemput` dan mengembalikannya di objek permintaan. `estimasi_harga` tetap biaya cucian saja; app menjumlahkan `estimasi_harga + ongkir`.

Selama backend belum mendukung, app menulis ringkasan di awal `catatan`, misalnya `[Jemput + antar · 3 km · ongkir Rp 9.000] Cuci pisah`, supaya kasir tetap tahu. Catatan pengguna dibatasi 205 karakter agar total tetap ≤255. Setelah backend menyimpan `jenis_antar`, tag ini bisa dihapus.

Saat permintaan `jemput_antar` dikonfirmasi menjadi transaksi, server membuat `antar` di transaksi (lihat di bawah) dengan alamat yang sama.

## GET /transaksi/{id} (tambahan)

```json
"antar": {
  "status": "menunggu",
  "jenis_antar": "antar",
  "alamat": "Jl. Melati No. 7, RT 2",
  "jarak_km": 3.32,
  "ongkir": 6000
}
```

`antar` `null` jika pelanggan mengambil sendiri. Status: `menunggu`, `dijadwalkan`, `diantar`, `selesai`, `ditolak`, `dibatalkan`. Ongkir yang sudah disetujui sebaiknya masuk ke `grand_total`.

## POST /transaksi/{id}/antar (baru)

Pelanggan meminta cucian yang dibawa sendiri ke outlet diantar pulang (Antar saja). Hanya untuk transaksi milik pelanggan yang belum `diambil` dan belum punya `antar`.

Body: `{ "id_alamat": 3, "jenis_antar": "antar", "jarak_km": 3.32, "ongkir": 6000 }`. `jarak_km`/`ongkir` hanya perkiraan app.

Response `201`: objek transaksi detail dengan `antar` terisi. Error: `404 NOT_FOUND` (transaksi/alamat bukan milik pelanggan), `409 DELIVERY_EXISTS`, `409 ALREADY_COLLECTED`, `422 VALIDATION_ERROR`.

Selama endpoint ini belum ada, app menampilkan "Outlet belum membuka permintaan antar dari aplikasi. Hubungi outlet untuk minta diantar." saat server menjawab 404/405.
