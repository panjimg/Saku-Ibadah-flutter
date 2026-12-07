class DoaModel {
  const DoaModel({
    required this.id,
    required this.nama,
    required this.arab,
    required this.latin,
    required this.terjemahan,
    this.sumber = '',
  });

  final String id;
  final String nama;
  final String arab;
  final String latin;
  final String terjemahan;
  final String sumber;

  factory DoaModel.fromJson(Map<String, dynamic> json) {
    String firstValue(List<String> keys) {
      for (final key in keys) {
        final value = json[key]?.toString().trim();
        if (value != null && value.isNotEmpty) return value;
      }
      return '';
    }

    return DoaModel(
      id: firstValue(['id', 'grup']),
      nama: firstValue(['nama', 'doa', 'judul', 'grup']),
      arab: firstValue(['ar', 'arab', 'ayat']),
      latin: firstValue(['tr', 'latin']),
      terjemahan: firstValue(['idn', 'artinya', 'terjemahan']),
      sumber: firstValue(['tentang', 'sumber', 'tag']),
    );
  }
}
