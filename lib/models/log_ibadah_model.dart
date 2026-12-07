class LogIbadah {
  const LogIbadah({
    this.id,
    required this.tanggal,
    required this.namaSholat,
    required this.isSelesai,
    required this.catatan,
    this.isTepatWaktu = false,
    this.waktuSelesai,
  });

  final int? id;
  final String tanggal;
  final String namaSholat;
  final bool isSelesai;
  final String catatan;
  final bool isTepatWaktu;
  final String? waktuSelesai;

  factory LogIbadah.fromMap(Map<String, Object?> map) {
    return LogIbadah(
      id: map['id'] as int?,
      tanggal: map['tanggal'] as String,
      namaSholat: map['nama_sholat'] as String,
      isSelesai: map['is_selesai'] == 1,
      catatan: map['catatan'] as String? ?? '',
      isTepatWaktu: map['is_tepat_waktu'] == 1,
      waktuSelesai: map['waktu_selesai'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'tanggal': tanggal,
      'nama_sholat': namaSholat,
      'is_selesai': isSelesai ? 1 : 0,
      'catatan': catatan,
      'is_tepat_waktu': isTepatWaktu ? 1 : 0,
      'waktu_selesai': waktuSelesai,
    };
  }
}
