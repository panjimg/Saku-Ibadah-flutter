import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/database_helper.dart';
import '../models/jadwal_model.dart';
import '../models/log_ibadah_model.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import 'doa_screen.dart';
import 'kiblat_screen.dart';
import 'quran_screen.dart';
import 'statistik_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _apiService = ApiService();
  final _database = DatabaseHelper.instance;
  final _notificationService = NotificationService.instance;

  CityModel _selectedCity = const CityModel(id: '1203', lokasi: 'KAB. BEKASI');
  DateTime _today = DateTime.now();
  JadwalModel? _schedule;
  List<LogIbadah> _logs = [];
  bool _isLoading = true;
  bool _notificationsEnabled = false;
  bool _preAdzanEnabled = false;
  bool _notificationBusy = true;
  String? _errorMessage;
  String? _quranBookmark;

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_today);

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
    _loadToday();
    _loadQuranBookmark();
  }

  Future<void> _loadQuranBookmark() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString('quran.last_read');
      if (saved == null) return;
      final bookmark = jsonDecode(saved);
      if (bookmark is! Map) return;
      final name = bookmark['surahName']?.toString();
      final surah = bookmark['surah']?.toString();
      final ayah = bookmark['ayah']?.toString();
      if (!mounted) return;
      setState(() {
        _quranBookmark = name != null
            ? '$name · Ayat $ayah'
            : 'Surah $surah · Ayat $ayah';
      });
    } catch (error) {
      _showMessage('Gagal membaca penanda Al-Qur’an: ${_readableError(error)}');
    }
  }

  Future<void> _openQuran() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const QuranScreen()));
    await _loadQuranBookmark();
  }

  void _openScreen(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _initializeNotifications() async {
    try {
      final enabled = await _notificationService.initialize();
      final preAdzanEnabled = await _notificationService.isPreAdzanEnabled();
      if (!mounted) return;
      setState(() {
        _notificationsEnabled = enabled;
        _preAdzanEnabled = preAdzanEnabled;
      });
      final schedule = _schedule;
      if (enabled && schedule != null) {
        await _scheduleNotifications(schedule, _today);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Gagal menyiapkan notifikasi: ${_readableError(error)}');
      }
    } finally {
      if (mounted) setState(() => _notificationBusy = false);
    }
  }

  Future<void> _loadToday() async {
    final today = DateTime.now();
    setState(() {
      _today = today;
      _isLoading = true;
      _errorMessage = null;
      _schedule = null;
    });

    try {
      final logs = await _database.ensureDailyLogs(
        DateFormat('yyyy-MM-dd').format(today),
      );
      if (!mounted) return;
      setState(() => _logs = logs);

      final schedule = await _apiService.fetchSchedule(
        cityId: _selectedCity.id,
        date: today,
      );
      if (!mounted) return;
      setState(() {
        _schedule = schedule;
        _isLoading = false;
      });
      if (_notificationsEnabled) {
        await _scheduleNotifications(schedule, today);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = _readableError(error);
      });
    }
  }

  Future<void> _scheduleNotifications(
    JadwalModel schedule,
    DateTime date,
  ) async {
    try {
      await _notificationService.jadwalkanSemuaSholat(schedule, date);
    } catch (error) {
      _showMessage('Gagal menjadwalkan pengingat: ${_readableError(error)}');
    }
  }

  Future<void> _toggleNotifications() async {
    if (_notificationBusy) return;
    setState(() => _notificationBusy = true);
    try {
      if (_notificationsEnabled) {
        await _notificationService.cancelAllPrayerNotifications();
        await _notificationService.setEnabled(false);
        if (!mounted) return;
        setState(() => _notificationsEnabled = false);
        _showMessage('Pengingat waktu sholat dinonaktifkan.');
        return;
      }

      final schedule = _schedule;
      if (schedule == null) {
        _showMessage('Muat jadwal sholat terlebih dahulu.');
        return;
      }
      if (!await _notificationService.requestNotificationPermission()) {
        _showMessage('Izin notifikasi belum diberikan.');
        return;
      }
      if (!await _notificationService.requestExactAlarmPermission()) {
        _showMessage(
          'Izin alarm tepat diperlukan agar pengingat muncul tepat waktu.',
        );
        return;
      }

      final count = await _notificationService.jadwalkanSemuaSholat(
        schedule,
        _today,
      );
      await _notificationService.setEnabled(true);
      if (!mounted) return;
      setState(() => _notificationsEnabled = true);
      _showMessage(
        count == 0
            ? 'Semua waktu sholat hari ini telah terlewat.'
            : 'Notifikasi sholat hari ini telah dijadwalkan ($count).',
      );
    } catch (error) {
      _showMessage('Gagal mengatur pengingat: ${_readableError(error)}');
    } finally {
      if (mounted) setState(() => _notificationBusy = false);
    }
  }

  Future<void> _togglePreAdzan(bool enabled) async {
    if (_notificationBusy) return;
    setState(() => _notificationBusy = true);
    try {
      if (_notificationsEnabled) {
        final schedule = _schedule;
        if (schedule == null) {
          throw StateError('Jadwal sholat belum dimuat.');
        }
        await _notificationService.jadwalkanSemuaSholat(
          schedule,
          _today,
          preAdzanEnabled: enabled,
        );
      }
      await _notificationService.setPreAdzanEnabled(enabled);
      if (!mounted) return;
      setState(() => _preAdzanEnabled = enabled);
      _showMessage(
        enabled
            ? 'Pengingat 5 menit sebelum adzan diaktifkan.'
            : 'Pengingat 5 menit sebelum adzan dinonaktifkan.',
      );
    } catch (error) {
      _showMessage('Gagal mengatur pengingat: ${_readableError(error)}');
    } finally {
      if (mounted) setState(() => _notificationBusy = false);
    }
  }

  Future<void> _testNotification() async {
    try {
      if (!await _notificationService.requestNotificationPermission()) {
        _showMessage('Izin notifikasi belum diberikan.');
        return;
      }
      await _notificationService.showTestNotification();
      _showMessage('Notifikasi tes telah dikirim.');
    } catch (error) {
      _showMessage('Gagal mengirim notifikasi tes: ${_readableError(error)}');
    }
  }

  String _readableError(Object error) {
    final message = error.toString();
    return message.startsWith('Exception: ')
        ? message.substring('Exception: '.length)
        : message;
  }

  Future<void> _chooseCity() async {
    final city = await showDialog<CityModel>(
      context: context,
      builder: (context) => _CitySearchDialog(apiService: _apiService),
    );
    if (city == null || !mounted) return;
    setState(() => _selectedCity = city);
    await _loadToday();
  }

  Future<void> _setPrayerStatus(LogIbadah log, bool isCompleted) async {
    try {
      final now = DateTime.now();
      if (isCompleted && _schedule == null) {
        throw StateError('Jadwal sholat belum dimuat untuk menilai ketepatan.');
      }
      await _database.updatePrayerStatus(
        log,
        isCompleted: isCompleted,
        isOnTime: isCompleted && _isWithinPrayerWindow(log.namaSholat, now),
        completedAt: isCompleted ? now : null,
      );
      await _refreshLogs();
    } catch (error) {
      _showMessage('Gagal memperbarui checklist: ${_readableError(error)}');
    }
  }

  bool _isWithinPrayerWindow(String prayerName, DateTime now) {
    final schedule = _schedule;
    if (schedule == null) return false;
    final prayerIndex = DatabaseHelper.prayerNames.indexOf(prayerName);
    if (prayerIndex < 0) return false;

    DateTime scheduledTime(String name) {
      final parts = schedule.waktuSholat[name]!.split(':');
      if (parts.length != 2) {
        throw FormatException('Format jadwal sholat "$name" tidak valid.');
      }
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      return DateTime(now.year, now.month, now.day, hour, minute);
    }

    final startsAt = scheduledTime(prayerName);
    if (now.isBefore(startsAt)) return false;
    if (prayerIndex == DatabaseHelper.prayerNames.length - 1) return true;
    final nextPrayer = DatabaseHelper.prayerNames[prayerIndex + 1];
    return now.isBefore(scheduledTime(nextPrayer));
  }

  Future<void> _editNote(LogIbadah log) async {
    final note = await showDialog<String>(
      context: context,
      builder: (context) => _PrayerNoteDialog(
        prayerName: log.namaSholat,
        initialNote: log.catatan,
      ),
    );

    if (note == null || !mounted) return;
    try {
      await _database.updateLog(
        LogIbadah(
          id: log.id,
          tanggal: log.tanggal,
          namaSholat: log.namaSholat,
          isSelesai: log.isSelesai,
          catatan: note,
        ),
      );
      await _refreshLogs();
    } catch (error) {
      _showMessage('Gagal menyimpan catatan: ${_readableError(error)}');
    }
  }

  Future<void> _resetToday() async {
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset checklist?'),
        content: const Text(
          'Semua status dan catatan ibadah hari ini akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (shouldReset != true) return;

    try {
      await _database.deleteLogsForDate(_dateKey);
      final logs = await _database.ensureDailyLogs(_dateKey);
      if (!mounted) return;
      setState(() => _logs = logs);
      _showMessage('Checklist hari ini sudah direset.');
    } catch (error) {
      _showMessage('Gagal mereset checklist: ${_readableError(error)}');
    }
  }

  Future<void> _refreshLogs() async {
    final logs = await _database.getLogsForDate(_dateKey);
    if (mounted) setState(() => _logs = logs);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final completedCount = _logs.where((log) => log.isSelesai).length;
    final progress = completedCount / DatabaseHelper.prayerNames.length;
    final dateText = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_today);
    final location = _schedule?.lokasi ?? _selectedCity.lokasi;
    final region = _schedule?.daerah;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.mosque_rounded, color: Color(0xFF047857)),
            SizedBox(width: 10),
            Text('SakuIbadah', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _notificationBusy ? null : _testNotification,
            tooltip: 'Tes notifikasi',
            icon: const Icon(Icons.notification_important_outlined),
          ),
          IconButton(
            onPressed: _notificationBusy ? null : _toggleNotifications,
            tooltip: _notificationsEnabled
                ? 'Nonaktifkan pengingat'
                : 'Aktifkan pengingat',
            icon: _notificationBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _notificationsEnabled
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                  ),
          ),
          IconButton(
            onPressed: _resetToday,
            tooltip: 'Reset checklist hari ini',
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadToday,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _buildSummaryCard(
              location: location,
              region: region,
              dateText: dateText,
              completedCount: completedCount,
              progress: progress,
            ),
            const SizedBox(height: 14),
            _buildQuickAccess(),
            const SizedBox(height: 10),
            _buildPreAdzanSetting(),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Jadwal sholat',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF173B30),
                    ),
                  ),
                ),
                if (_isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  TextButton.icon(
                    onPressed: _loadToday,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Muat ulang'),
                  ),
              ],
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              _buildErrorCard(),
            ],
            const SizedBox(height: 8),
            for (final prayer in DatabaseHelper.prayerNames)
              _buildPrayerCard(prayer),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Semoga hari ini lebih dekat dengan kebaikan.',
                style: TextStyle(color: Color(0xFF71847B), fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccess() {
    final actions = [
      _HomeAction(
        label: 'Statistik',
        icon: Icons.insights_rounded,
        onTap: () => _openScreen(const StatistikScreen()),
      ),
      _HomeAction(
        label: 'Arah Kiblat',
        icon: Icons.explore_rounded,
        onTap: () => _openScreen(const KiblatScreen()),
      ),
      _HomeAction(
        label: 'Al-Qur’an',
        icon: Icons.menu_book_rounded,
        onTap: _openQuran,
      ),
      _HomeAction(
        label: 'Doa harian',
        icon: Icons.volunteer_activism_rounded,
        onTap: () => _openScreen(const DoaScreen()),
      ),
    ];
    return Column(
      children: [
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.45,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: actions.map((action) {
            return Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: action.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(action.icon, color: const Color(0xFF047857)),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          action.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE9F5EF),
              child: Icon(Icons.bookmark_rounded, color: Color(0xFF047857)),
            ),
            title: const Text(
              'Lanjutkan bacaan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(_quranBookmark ?? 'Buka mushaf Al-Qur’an'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: _openQuran,
          ),
        ),
      ],
    );
  }

  Widget _buildPreAdzanSetting() {
    return Card(
      margin: EdgeInsets.zero,
      child: SwitchListTile(
        secondary: const Icon(
          Icons.notifications_active_outlined,
          color: Color(0xFF047857),
        ),
        title: const Text(
          'Pengingat sebelum adzan',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          _notificationsEnabled
              ? 'Ingatkan 5 menit sebelum setiap waktu sholat.'
              : 'Aktifkan pengingat utama untuk menjadwalkan notifikasi.',
        ),
        value: _preAdzanEnabled,
        onChanged: _notificationBusy ? null : _togglePreAdzan,
        activeThumbColor: const Color(0xFF047857),
      ),
    );
  }

  Widget _buildSummaryCard({
    required String location,
    required String? region,
    required String dateText,
    required int completedCount,
    required double progress,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF047857), Color(0xFF0F9B78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF047857).withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded, color: Colors.white70),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  dateText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          InkWell(
            onTap: _chooseCity,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: Colors.white70),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (region != null && region.isNotEmpty)
                          Text(
                            region,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$completedCount / ${DatabaseHelper.prayerNames.length} Sholat Selesai',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Text(
                '${(progress * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.wifi_off_rounded, color: Color(0xFFB45309)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jadwal belum dapat dimuat',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: Color(0xFF71847B),
                      fontSize: 13,
                    ),
                  ),
                  TextButton(
                    onPressed: _loadToday,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerCard(String prayerName) {
    LogIbadah? log;
    for (final item in _logs) {
      if (item.namaSholat == prayerName) {
        log = item;
        break;
      }
    }
    final time = _schedule?.waktuSholat[prayerName] ?? '--:--';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFE9F5EF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.access_time_rounded,
                color: Color(0xFF047857),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prayerName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF173B30),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    log?.catatan.isNotEmpty == true
                        ? log!.catatan
                        : 'Belum ada catatan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF71847B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              time,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF047857),
              ),
            ),
            IconButton(
              tooltip: 'Edit catatan $prayerName',
              onPressed: log == null ? null : () => _editNote(log!),
              icon: const Icon(Icons.edit_note_rounded),
              color: const Color(0xFF64756D),
            ),
            Checkbox(
              value: log?.isSelesai ?? false,
              onChanged: log == null
                  ? null
                  : (value) => _setPrayerStatus(log!, value ?? false),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _apiService.dispose();
    super.dispose();
  }
}

class _HomeAction {
  const _HomeAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _PrayerNoteDialog extends StatefulWidget {
  const _PrayerNoteDialog({
    required this.prayerName,
    required this.initialNote,
  });

  final String prayerName;
  final String initialNote;

  @override
  State<_PrayerNoteDialog> createState() => _PrayerNoteDialogState();
}

class _PrayerNoteDialogState extends State<_PrayerNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Catatan ${widget.prayerName}'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 120,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Contoh: Berjamaah di masjid',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _CitySearchDialog extends StatefulWidget {
  const _CitySearchDialog({required this.apiService});

  final ApiService apiService;

  @override
  State<_CitySearchDialog> createState() => _CitySearchDialogState();
}

class _CitySearchDialogState extends State<_CitySearchDialog> {
  final _controller = TextEditingController();
  List<CityModel> _cities = [];
  bool _isSearching = false;
  String? _errorMessage;

  Future<void> _search() async {
    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });
    try {
      final cities = await widget.apiService.searchCities(_controller.text);
      if (!mounted) return;
      setState(() {
        _cities = cities;
        _isSearching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString();
        _isSearching = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pilih kota'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Contoh: Bekasi',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: _isSearching ? null : _search,
                  icon: const Icon(Icons.search_rounded),
                  tooltip: 'Cari kota',
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_isSearching)
              const Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              )
            else if (_errorMessage != null)
              Text(
                _errorMessage!,
                style: const TextStyle(color: Color(0xFFB42318)),
              )
            else if (_cities.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Cari nama kota atau kabupaten.'),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _cities.length,
                  itemBuilder: (context, index) {
                    final city = _cities[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.location_city_rounded,
                        color: Color(0xFF047857),
                      ),
                      title: Text(city.lokasi),
                      subtitle: Text('ID kota ${city.id}'),
                      onTap: () => Navigator.pop(context, city),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}
