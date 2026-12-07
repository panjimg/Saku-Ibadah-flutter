import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';

class KiblatScreen extends StatefulWidget {
  const KiblatScreen({super.key});

  @override
  State<KiblatScreen> createState() => _KiblatScreenState();
}

class _KiblatScreenState extends State<KiblatScreen> {
  StreamSubscription<CompassEvent>? _compassSubscription;
  double? _heading;
  double? _qiblaBearing;
  String? _locationError;
  bool? _compassSupported;
  bool _loadingLocation = true;

  double? get _relativeBearing {
    if (_heading == null || _qiblaBearing == null) return null;
    return (_qiblaBearing! - _heading! + 360) % 360;
  }

  bool get _isAligned {
    final bearing = _relativeBearing;
    if (bearing == null) return false;
    final difference = bearing > 180 ? 360 - bearing : bearing;
    return difference <= 5;
  }

  @override
  void initState() {
    super.initState();
    _listenToCompass();
    _loadLocation();
  }

  void _listenToCompass() {
    final events = FlutterCompass.events;
    if (events == null) {
      setState(() => _compassSupported = false);
      return;
    }
    _compassSubscription = events.listen(
      (event) {
        if (!mounted) return;
        setState(() {
          _compassSupported = true;
          _heading = event.heading;
        });
      },
      onError: (Object error) {
        if (mounted) setState(() => _compassSupported = false);
      },
    );
  }

  Future<void> _loadLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Layanan lokasi perangkat sedang nonaktif.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw StateError('Izin lokasi belum diberikan.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw StateError(
          'Izin lokasi ditolak permanen. Aktifkan melalui Pengaturan aplikasi.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _qiblaBearing = _calculateBearing(
          position.latitude,
          position.longitude,
        );
        _loadingLocation = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.toString().replaceFirst('Bad state: ', '');
        _loadingLocation = false;
      });
    }
  }

  double _calculateBearing(double latitude, double longitude) {
    const kaabaLatitude = 21.422487;
    const kaabaLongitude = 39.826206;
    final lat1 = latitude * math.pi / 180;
    final lat2 = kaabaLatitude * math.pi / 180;
    final deltaLongitude = (kaabaLongitude - longitude) * math.pi / 180;
    final y = math.sin(deltaLongitude) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(deltaLongitude);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  @override
  void dispose() {
    _compassSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final relativeBearing = _relativeBearing;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Kompas Kiblat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Perbarui lokasi',
            onPressed: _loadingLocation ? null : _loadLocation,
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 25, 20, 28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE7EFEB)),
            ),
            child: Column(
              children: [
                Text(
                  _isAligned
                      ? 'Arah Kiblat sudah tepat'
                      : 'Putar ponsel menuju Ka’bah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _isAligned
                        ? const Color(0xFF047857)
                        : const Color(0xFF173B30),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: 250,
                  height: 250,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFDCEAE3),
                            width: 12,
                          ),
                          color: const Color(0xFFF4F8F6),
                        ),
                      ),
                      const Positioned(
                        top: 17,
                        child: Text(
                          'N',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF71847B),
                          ),
                        ),
                      ),
                      if (relativeBearing != null)
                        Transform.rotate(
                          angle: relativeBearing * math.pi / 180,
                          child: const Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: EdgeInsets.only(top: 38),
                              child: Icon(
                                Icons.navigation_rounded,
                                size: 78,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ),
                        )
                      else
                        const Icon(
                          Icons.explore_rounded,
                          size: 82,
                          color: Color(0xFF9BAAA3),
                        ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                        child: const Icon(
                          Icons.circle,
                          size: 12,
                          color: Color(0xFF173B30),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _qiblaBearing == null
                      ? '--°'
                      : '${_qiblaBearing!.round()}° dari utara',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _heading == null
                      ? 'Menunggu sensor kompas…'
                      : 'Arah ponsel ${_heading!.round()}°',
                  style: const TextStyle(color: Color(0xFF71847B)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_loadingLocation)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Text('Mendapatkan koordinat GPS…'),
                  ],
                ),
              ),
            )
          else if (_locationError != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_locationError!),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _loadLocation,
                          child: const Text('Coba lagi'),
                        ),
                        if (_locationError!.contains('permanen'))
                          TextButton(
                            onPressed: Geolocator.openAppSettings,
                            child: const Text('Buka pengaturan'),
                          ),
                        if (_locationError!.contains('nonaktif'))
                          TextButton(
                            onPressed: Geolocator.openLocationSettings,
                            child: const Text('Aktifkan lokasi'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_compassSupported == false)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Perangkat ini tidak menyediakan sensor kompas. '
                  'Arah Kiblat real-time tidak tersedia.',
                ),
              ),
            ),
          if (_compassSupported == true && _heading == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Sensor terdeteksi, tetapi heading belum tersedia. '
                  'Gerakkan ponsel membentuk angka delapan untuk kalibrasi.',
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Jauhkan ponsel dari benda bermagnet dan kalibrasikan sensor '
            'jika arah kompas tidak stabil.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF71847B)),
          ),
        ],
      ),
    );
  }
}
