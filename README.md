# SakuIbadah

Aplikasi Flutter untuk melihat jadwal sholat harian dan mencatat checklist ibadah.
Jadwal diambil dari MyQuran API v2, sementara status dan catatan disimpan lokal
menggunakan SQLite.

## Menjalankan aplikasi

Pastikan Flutter SDK sudah terpasang, lalu jalankan dari folder proyek:

```shell
flutter pub get
flutter run
```

Koneksi internet diperlukan untuk memuat jadwal dan mencari kota. Checklist tetap
disimpan di perangkat. Kota awal adalah Kabupaten Bekasi; gunakan tombol lokasi
untuk mencari dan memilih kota lain.

Pengingat notifikasi dapat diaktifkan melalui ikon lonceng di AppBar. Pada
Android, izinkan notifikasi dan alarm tepat saat diminta. Pengingat hanya dibuat
untuk waktu sholat yang belum lewat pada hari ini dan akan diperbarui ketika
jadwal atau kota berubah. Ikon notifikasi di sebelahnya mengirim notifikasi tes.

## Struktur utama

- `lib/models/`: model jadwal, kota, dan log ibadah.
- `lib/services/api_service.dart`: pemanggilan MyQuran API.
- `lib/services/notification_service.dart`: izin, zona waktu, dan penjadwalan
  notifikasi lokal.
- `lib/database/database_helper.dart`: pembuatan tabel dan operasi SQLite.
- `lib/screens/home_screen.dart`: tampilan, checklist, catatan, pencarian kota,
  dan reset harian.

Nama database `saku_ibadah.db` memiliki tabel `log_ibadah`; satu baris dibuat
untuk setiap dari lima waktu sholat pada tanggal yang dibuka.
