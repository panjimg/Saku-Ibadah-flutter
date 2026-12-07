# SakuIbadah

Aplikasi Flutter untuk melihat jadwal sholat harian dan mencatat checklist ibadah.
Jadwal diambil dari MyQuran API v2, sementara status dan catatan disimpan lokal
menggunakan SQLite. Statistik, tren, dan streak dihitung dari log lokal; status
tepat waktu berarti checklist ditandai sejak waktu sholat hingga sebelum waktu
sholat berikutnya.

## Menjalankan aplikasi

Pastikan Flutter SDK sudah terpasang, lalu jalankan dari folder proyek:

```shell
flutter pub get
flutter run
```

Koneksi internet diperlukan untuk memuat jadwal dan mencari kota. Checklist tetap
disimpan di perangkat. Kota awal adalah Kabupaten Bekasi; gunakan tombol lokasi
untuk mencari dan memilih kota lain.

Al-Qur’an dan doa harian dimuat dari EQuran.id. Penanda bacaan terakhir disimpan
di perangkat. Kompas Kiblat memerlukan izin lokasi saat digunakan dan sensor
kompas/magnetometer yang didukung oleh perangkat.

Pengingat notifikasi dapat diaktifkan melalui ikon lonceng di AppBar. Pada
Android, izinkan notifikasi dan alarm tepat saat diminta. Pengingat hanya dibuat
untuk waktu sholat yang belum lewat pada hari ini dan akan diperbarui ketika
jadwal atau kota berubah. Switch pada halaman utama mengatur pengingat lima
menit sebelum adzan secara terpisah. Android menggunakan channel `channel_adzan`
dan `channel_pre_adzan`; suara channel dapat diatur dari pengaturan notifikasi
Android. Proyek ini belum menyertakan rekaman audio adzan khusus. Ikon notifikasi
tes mengirim notifikasi untuk channel adzan.

## Struktur utama

- `lib/models/`: model jadwal, kota, dan log ibadah.
- `lib/services/api_service.dart`: pemanggilan MyQuran API dan EQuran.id.
- `lib/services/notification_service.dart`: izin, zona waktu, dan penjadwalan
  notifikasi lokal.
- `lib/database/database_helper.dart`: pembuatan tabel dan operasi SQLite.
- `lib/screens/home_screen.dart`: tampilan utama, checklist, dan pintasan fitur.
- `lib/screens/statistik_screen.dart`: ringkasan, grafik, badge, dan heatmap.
- `lib/screens/kiblat_screen.dart`: posisi dan kompas arah Kiblat.
- `lib/screens/quran_screen.dart` dan `lib/screens/doa_screen.dart`: mushaf,
  penanda bacaan lokal, dan kumpulan doa.

Nama database `saku_ibadah.db` memiliki tabel `log_ibadah`; satu baris dibuat
untuk setiap dari lima waktu sholat pada tanggal yang dibuka.
