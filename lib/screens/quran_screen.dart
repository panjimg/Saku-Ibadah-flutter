import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/surah_model.dart';
import '../services/api_service.dart';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  static const _bookmarkKey = 'quran.last_read';

  final _apiService = ApiService();
  final _searchController = TextEditingController();
  final _targetVerseKey = GlobalKey();
  List<SurahModel> _surahs = [];
  SurahModel? _selectedSurah;
  int? _bookmarkSurah;
  int? _bookmarkAyah;
  String _query = '';
  bool _loading = true;
  bool _loadingDetail = false;
  String? _error;
  String? _detailError;

  List<SurahModel> get _filteredSurahs => _surahs
      .where(
        (surah) =>
            surah.namaLatin.toLowerCase().contains(_query.toLowerCase()) ||
            surah.arti.toLowerCase().contains(_query.toLowerCase()),
      )
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final bookmark = preferences.getString(_bookmarkKey);
      if (bookmark != null) {
        final decoded = jsonDecode(bookmark);
        if (decoded is Map) {
          _bookmarkSurah = int.tryParse(decoded['surah']?.toString() ?? '');
          _bookmarkAyah = int.tryParse(decoded['ayah']?.toString() ?? '');
        }
      }
      final surahs = await _apiService.fetchSurahs();
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _loading = false;
      });
      final surahNumber = _bookmarkSurah;
      if (surahNumber != null) {
        await _openSurah(surahNumber, targetAyah: _bookmarkAyah);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openSurah(int number, {int? targetAyah}) async {
    setState(() {
      _loadingDetail = true;
      _detailError = null;
    });
    try {
      final detail = await _apiService.fetchSurahDetail(number);
      if (!mounted) return;
      setState(() {
        _selectedSurah = detail;
        _loadingDetail = false;
        if (targetAyah != null) _bookmarkAyah = targetAyah;
      });
      if (targetAyah != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final targetContext = _targetVerseKey.currentContext;
          if (targetContext != null) {
            Scrollable.ensureVisible(
              targetContext,
              duration: const Duration(milliseconds: 350),
              alignment: 0.1,
            );
          }
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _detailError = error.toString();
        _loadingDetail = false;
      });
    }
  }

  Future<void> _saveBookmark(SurahModel surah, AyatModel ayah) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _bookmarkKey,
      jsonEncode({
        'surah': surah.nomor,
        'surahName': surah.namaLatin,
        'ayah': ayah.nomorAyat,
      }),
    );
    if (!mounted) return;
    setState(() {
      _bookmarkSurah = surah.nomor;
      _bookmarkAyah = ayah.nomorAyat;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Penanda disimpan: ${surah.namaLatin}, ayat ${ayah.nomorAyat}.',
          ),
        ),
      );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _selectedSurah == null
            ? null
            : IconButton(
                tooltip: 'Daftar surah',
                onPressed: () => setState(() => _selectedSurah = null),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
        title: Text(
          _selectedSurah?.namaLatin ?? 'Al-Qur’an',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError(_error!, _initialize)
          : _selectedSurah == null
          ? _buildSurahList()
          : _buildAyatList(_selectedSurah!),
    );
  }

  Widget _buildSurahList() {
    final savedSurah = _surahs.where((item) => item.nomor == _bookmarkSurah);
    final savedName = savedSurah.isEmpty ? null : savedSurah.first.namaLatin;
    return Column(
      children: [
        if (_bookmarkSurah != null)
          Card(
            margin: const EdgeInsets.fromLTRB(20, 10, 20, 6),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE9F5EF),
                child: Icon(Icons.bookmark_rounded, color: Color(0xFF047857)),
              ),
              title: const Text(
                'Lanjutkan bacaan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${savedName ?? 'Surah $_bookmarkSurah'} · Ayat ${_bookmarkAyah ?? 1}',
              ),
              trailing: const Icon(Icons.arrow_forward_rounded),
              onTap: () =>
                  _openSurah(_bookmarkSurah!, targetAyah: _bookmarkAyah),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value.trim()),
            decoration: InputDecoration(
              hintText: 'Cari surah',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE7EFEB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE7EFEB)),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: _filteredSurahs.length,
            itemBuilder: (context, index) {
              final surah = _filteredSurahs[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE9F5EF),
                    child: Text(
                      '${surah.nomor}',
                      style: const TextStyle(
                        color: Color(0xFF047857),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  title: Text(
                    surah.namaLatin,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${surah.arti} · ${surah.jumlahAyat} ayat · ${surah.tempatTurun}',
                  ),
                  trailing: Text(
                    surah.nama,
                    style: const TextStyle(fontSize: 18),
                  ),
                  onTap: () => _openSurah(surah.nomor),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAyatList(SurahModel surah) {
    if (_loadingDetail) return const Center(child: CircularProgressIndicator());
    if (_detailError != null) {
      return _buildError(_detailError!, () {
        _openSurah(surah.nomor);
      });
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      itemCount: surah.ayat.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Card(
            color: const Color(0xFFE9F5EF),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    '${surah.namaLatin} · ${surah.arti}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text('${surah.jumlahAyat} ayat · ${surah.tempatTurun}'),
                ],
              ),
            ),
          );
        }
        final ayah = surah.ayat[index - 1];
        final isBookmark =
            _bookmarkSurah == surah.nomor && _bookmarkAyah == ayah.nomorAyat;
        return Card(
          key: isBookmark ? _targetVerseKey : null,
          margin: const EdgeInsets.only(top: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _saveBookmark(surah, ayah),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFFE9F5EF),
                        child: Text(
                          '${ayah.nomorAyat}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF047857),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        isBookmark
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: const Color(0xFF047857),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      ayah.teksArab,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 28,
                        height: 1.9,
                        color: Color(0xFF173B30),
                      ),
                    ),
                  ),
                  if (ayah.teksLatin.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      ayah.teksLatin,
                      style: const TextStyle(
                        color: Color(0xFF047857),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(ayah.teksIndonesia, style: const TextStyle(height: 1.5)),
                  const SizedBox(height: 8),
                  const Text(
                    'Ketuk untuk menyimpan sebagai bacaan terakhir',
                    style: TextStyle(fontSize: 11, color: Color(0xFF71847B)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildError(String error, VoidCallback retry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Data belum dapat dimuat.\n$error'),
            const SizedBox(height: 12),
            FilledButton(onPressed: retry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
