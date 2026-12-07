import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/jadwal_model.dart';
import '../models/surah_model.dart';
import '../models/doa_model.dart';

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static const _host = 'api.myquran.com';
  final http.Client _client;

  void dispose() {
    _client.close();
  }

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

  Future<List<SurahModel>> fetchSurahs() async {
    final data = await _getEquranData(Uri.https('equran.id', '/api/v2/surat'));
    if (data is! List) {
      throw const FormatException('Daftar surah dari EQuran.id tidak valid.');
    }
    return data
        .map((item) {
          if (item is! Map) {
            throw const FormatException(
              'Data surah dari EQuran.id tidak valid.',
            );
          }
          return SurahModel.fromJson(Map<String, dynamic>.from(item));
        })
        .toList(growable: false);
  }

  Future<SurahModel> fetchSurahDetail(int surahNumber) async {
    if (surahNumber < 1 || surahNumber > 114) {
      throw RangeError.range(surahNumber, 1, 114, 'surahNumber');
    }
    final data = await _getEquranData(
      Uri.https('equran.id', '/api/v2/surat/$surahNumber'),
    );
    if (data is! Map) {
      throw const FormatException('Detail surah dari EQuran.id tidak valid.');
    }
    return SurahModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<List<DoaModel>> fetchDailyDuas() async {
    final data = await _getJson(Uri.https('equran.id', '/api/doa'));
    final list = data is List
        ? data
        : data is Map && data['data'] is List
        ? data['data'] as List
        : null;
    if (list == null) {
      throw const FormatException('Daftar doa dari EQuran.id tidak valid.');
    }
    return list
        .map((item) {
          if (item is! Map) {
            throw const FormatException('Data doa dari EQuran.id tidak valid.');
          }
          return DoaModel.fromJson(Map<String, dynamic>.from(item));
        })
        .toList(growable: false);
  }

  Future<Object?> _getData(Uri uri) async {
    final body = await _getJson(uri);
    if (body is! Map || body['status'] != true) {
      throw Exception(
        body is Map
            ? body['message']?.toString() ??
                  'Data tidak tersedia dari MyQuran API.'
            : 'Respons API tidak valid.',
      );
    }
    return body['data'];
  }

  Future<Object?> _getEquranData(Uri uri) async {
    final body = await _getJson(uri);
    if (body is! Map || body['code'] != 200 || body['data'] == null) {
      throw Exception(
        body is Map
            ? body['message']?.toString() ??
                  'Data tidak tersedia dari EQuran.id.'
            : 'Respons EQuran.id tidak valid.',
      );
    }
    return body['data'];
  }

  Future<Object?> _getJson(Uri uri) async {
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Server API merespons ${response.statusCode}.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    if (decoded is List) return decoded;
    throw const FormatException('Respons API tidak valid.');
  }
}
