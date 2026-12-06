import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:saku_ibadah/models/jadwal_model.dart';
import 'package:saku_ibadah/models/log_ibadah_model.dart';
import 'package:saku_ibadah/services/api_service.dart';

void main() {
  test('jadwal API dipetakan ke lima waktu sholat', () {
    final schedule = JadwalModel.fromJson({
      'id': 1203,
      'lokasi': 'KAB. BEKASI',
      'daerah': 'JAWA BARAT',
      'jadwal': {
        'tanggal': 'Minggu, 06/12/2026',
        'subuh': '04:07',
        'dzuhur': '11:47',
        'ashar': '15:12',
        'maghrib': '18:01',
        'isya': '19:16',
      },
    });

    expect(schedule.idKota, '1203');
    expect(schedule.lokasi, 'KAB. BEKASI');
    expect(schedule.waktuSholat['Subuh'], '04:07');
    expect(schedule.waktuSholat['Dzuhur'], '11:47');
    expect(schedule.waktuSholat['Ashar'], '15:12');
    expect(schedule.waktuSholat['Maghrib'], '18:01');
    expect(schedule.waktuSholat['Isya'], '19:16');
  });

  test('log ibadah menyimpan status SQLite sebagai integer', () {
    final log = LogIbadah(
      tanggal: '2026-12-06',
      namaSholat: 'Subuh',
      isSelesai: true,
      catatan: 'Berjamaah di masjid',
    );

    expect(log.toMap()['is_selesai'], 1);
    final restored = LogIbadah.fromMap({...log.toMap(), 'id': 1});
    expect(restored.isSelesai, isTrue);
    expect(restored.catatan, 'Berjamaah di masjid');
  });

  test('pencarian kota menerima data API berbentuk daftar', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/v2/sholat/kota/cari/bekasi');
      return http.Response(
        jsonEncode({
          'status': true,
          'data': [
            {'id': '1203', 'lokasi': 'KAB. BEKASI'},
            {'id': '1221', 'lokasi': 'KOTA BEKASI'},
          ],
        }),
        200,
      );
    });

    final cities = await ApiService(client: client).searchCities('bekasi');

    expect(cities.map((city) => city.id).toList(), ['1203', '1221']);
    expect(cities.first.lokasi, 'KAB. BEKASI');
    client.close();
  });
}
