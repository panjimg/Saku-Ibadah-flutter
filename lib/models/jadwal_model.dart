class CityModel {
  const CityModel({required this.id, required this.lokasi});

  final String id;
  final String lokasi;

  factory CityModel.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    final lokasi = json['lokasi']?.toString();
    if (id == null || lokasi == null) {
      throw const FormatException('Data kota tidak lengkap.');
    }
    return CityModel(id: id, lokasi: lokasi);
  }
}

class JadwalModel {
  const JadwalModel({
    required this.idKota,
    required this.lokasi,
    required this.daerah,
    required this.tanggal,
    required this.waktuSholat,
  });

  final String idKota;
  final String lokasi;
  final String daerah;
  final String tanggal;
  final Map<String, String> waktuSholat;

  factory JadwalModel.fromJson(Map<String, dynamic> json) {
    final jadwal = json['jadwal'];
    if (jadwal is! Map) {
      throw const FormatException('Data jadwal sholat tidak valid.');
    }

    final jadwalJson = Map<String, dynamic>.from(jadwal);
    String readTime(String key) {
      final value = jadwalJson[key]?.toString();
      if (value == null || value.isEmpty) {
        throw FormatException('Waktu sholat "$key" tidak tersedia.');
      }
      return value;
    }

    return JadwalModel(
      idKota: json['id']?.toString() ?? '',
      lokasi: json['lokasi']?.toString() ?? '',
      daerah: json['daerah']?.toString() ?? '',
      tanggal: jadwalJson['tanggal']?.toString() ?? '',
      waktuSholat: {
        'Subuh': readTime('subuh'),
        'Dzuhur': readTime('dzuhur'),
        'Ashar': readTime('ashar'),
        'Maghrib': readTime('maghrib'),
        'Isya': readTime('isya'),
      },
    );
  }
}
