class SurahModel {
  const SurahModel({
    required this.nomor,
    required this.nama,
    required this.namaLatin,
    required this.jumlahAyat,
    required this.tempatTurun,
    required this.arti,
    this.deskripsi = '',
    this.ayat = const [],
  });

  final int nomor;
  final String nama;
  final String namaLatin;
  final int jumlahAyat;
  final String tempatTurun;
  final String arti;
  final String deskripsi;
  final List<AyatModel> ayat;

  factory SurahModel.fromJson(Map<String, dynamic> json) {
    final ayatData = json['ayat'];
    return SurahModel(
      nomor: _asInt(json['nomor']),
      nama: json['nama']?.toString() ?? '',
      namaLatin: json['namaLatin']?.toString() ?? '',
      jumlahAyat: _asInt(json['jumlahAyat']),
      tempatTurun: json['tempatTurun']?.toString() ?? '',
      arti: json['arti']?.toString() ?? '',
      deskripsi: json['deskripsi']?.toString() ?? '',
      ayat: ayatData is List
          ? ayatData
                .whereType<Map>()
                .map(
                  (item) => AyatModel.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

class AyatModel {
  const AyatModel({
    required this.nomorAyat,
    required this.teksArab,
    required this.teksLatin,
    required this.teksIndonesia,
  });

  final int nomorAyat;
  final String teksArab;
  final String teksLatin;
  final String teksIndonesia;

  factory AyatModel.fromJson(Map<String, dynamic> json) {
    return AyatModel(
      nomorAyat: _asInt(json['nomorAyat']),
      teksArab: json['teksArab']?.toString() ?? '',
      teksLatin: json['teksLatin']?.toString() ?? '',
      teksIndonesia: json['teksIndonesia']?.toString() ?? '',
    );
  }
}

int _asInt(Object? value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
