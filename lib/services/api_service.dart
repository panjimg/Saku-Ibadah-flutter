import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/jadwal_model.dart';

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static const _host = 'api.myquran.com';
  final http.Client _client;

  Future<JadwalModel> fetchSchedule({
    required String cityId,
    required DateTime date,
  }) async {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final uri = Uri.https(
      _host,
      '/v2/sholat/jadwal/$cityId/${date.year}/$month/$day',
    );
    final data = await _getData(uri);
    if (data is! Map) {
      throw const FormatException('Data jadwal dari server tidak valid.');
    }
    return JadwalModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<List<CityModel>> searchCities(String keyword) async {
    final query = keyword.trim();
    if (query.isEmpty) {
      throw ArgumentError.value(keyword, 'keyword', 'Nama kota harus diisi.');
    }

    final uri = Uri.https(_host, '/v2/sholat/kota/cari/$query');
    final data = await _getData(uri);
    if (data is! List) {
      throw const FormatException('Daftar kota dari server tidak valid.');
    }
    return data
        .map((city) {
          if (city is! Map) {
            throw const FormatException('Data kota dari server tidak valid.');
          }
          return CityModel.fromJson(Map<String, dynamic>.from(city));
        })
        .toList(growable: false);
  }

  Future<Object?> _getData(Uri uri) async {
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Server jadwal sholat merespons ${response.statusCode}.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException('Respons API tidak valid.');
    }
    final body = Map<String, dynamic>.from(decoded);
    if (body['status'] != true) {
      throw Exception(
        body['message']?.toString() ?? 'Data tidak tersedia dari MyQuran API.',
      );
    }
    return body['data'];
  }
}
