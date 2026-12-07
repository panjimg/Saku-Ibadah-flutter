import 'package:flutter/material.dart';

import '../models/doa_model.dart';
import '../services/api_service.dart';

class DoaScreen extends StatefulWidget {
  const DoaScreen({super.key});

  @override
  State<DoaScreen> createState() => _DoaScreenState();
}

class _DoaScreenState extends State<DoaScreen> {
  final _apiService = ApiService();
  List<DoaModel> _doas = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDoas();
  }

  Future<void> _loadDoas() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doas = await _apiService.fetchDailyDuas();
      if (!mounted) return;
      setState(() {
        _doas = doas;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Doa Harian',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 38,
                      color: Color(0xFF71847B),
                    ),
                    const SizedBox(height: 12),
                    Text('Doa belum dapat dimuat.\n$_error'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadDoas,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadDoas,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Kumpulan doa untuk menemani aktivitas sehari-hari.',
                      style: TextStyle(color: Color(0xFF71847B)),
                    ),
                  ),
                  for (final doa in _doas) _buildDoaCard(doa),
                ],
              ),
            ),
    );
  }

  Widget _buildDoaCard(DoaModel doa) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              doa.nama.isEmpty ? 'Doa ${doa.id}' : doa.nama,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF173B30),
              ),
            ),
            const SizedBox(height: 16),
            if (doa.arab.isNotEmpty)
              Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  doa.arab,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.8,
                    color: Color(0xFF173B30),
                  ),
                ),
              ),
            if (doa.latin.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                doa.latin,
                style: const TextStyle(
                  color: Color(0xFF047857),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (doa.terjemahan.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(doa.terjemahan, style: const TextStyle(height: 1.5)),
            ],
            if (doa.sumber.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                doa.sumber,
                style: const TextStyle(fontSize: 12, color: Color(0xFF71847B)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
