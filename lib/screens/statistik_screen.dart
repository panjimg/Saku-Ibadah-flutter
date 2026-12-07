import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';

class StatistikScreen extends StatefulWidget {
  const StatistikScreen({super.key});

  @override
  State<StatistikScreen> createState() => _StatistikScreenState();
}

class _StatistikScreenState extends State<StatistikScreen> {
  final _database = DatabaseHelper.instance;
  DateTime _today = DateTime.now();
  List<DailyIbadahStat> _trend = [];
  List<DailyIbadahStat> _month = [];
  int _completed = 0;
  int _onTime = 0;
  int _streak = 0;
  int _rangeDays = 7;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _loading = true;
      _error = null;
      _today = today;
    });
    try {
      final rangeStart = today.subtract(Duration(days: _rangeDays - 1));
      final monthStart = DateTime(today.year, today.month);
      final values = await Future.wait([
        _database.getDailyStats(startDate: rangeStart, endDate: today),
        _database.getDailyStats(startDate: monthStart, endDate: today),
        _database.getOnTimeSummary(startDate: rangeStart, endDate: today),
        _database.getCurrentStreak(today: today),
      ]);
      if (!mounted) return;
      setState(() {
        _trend = values[0] as List<DailyIbadahStat>;
        _month = values[1] as List<DailyIbadahStat>;
        final summary = values[2] as Map<String, int>;
        _completed = summary['completed']!;
        _onTime = summary['onTime']!;
        _streak = values[3] as int;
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
  Widget build(BuildContext context) {
    final ratio = _completed == 0 ? 0.0 : _onTime / _completed;
    final monthCounts = {for (final item in _month) item.date: item.completed};

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Statistik Ibadah',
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
                    Text('Statistik gagal dimuat.\n$_error'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadStats,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _summaryCard(
                          icon: Icons.access_time_filled_rounded,
                          title: 'Tepat waktu',
                          value: '${(ratio * 100).round()}%',
                          detail: '$_onTime dari $_completed sholat',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _summaryCard(
                          icon: Icons.local_fire_department_rounded,
                          title: 'Streak saat ini',
                          value: '$_streak hari',
                          detail: '5 waktu lengkap per hari',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _buildBadges(),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tren sholat',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<int>(
                            segments: const [
                              ButtonSegment(value: 7, label: Text('7 hari')),
                              ButtonSegment(value: 30, label: Text('30 hari')),
                            ],
                            selected: {_rangeDays},
                            onSelectionChanged: (selection) {
                              setState(() => _rangeDays = selection.first);
                              _loadStats();
                            },
                          ),
                          const SizedBox(height: 18),
                          SizedBox(height: 220, child: _buildChart()),
                          const SizedBox(height: 6),
                          const Center(
                            child: Text(
                              'Jumlah sholat selesai (maks. 5 per hari)',
                              style: TextStyle(
                                color: Color(0xFF71847B),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Konsistensi ${DateFormat('MMMM yyyy', 'id_ID').format(_today)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _WeekdayLabel('Sen'),
                              _WeekdayLabel('Sel'),
                              _WeekdayLabel('Rab'),
                              _WeekdayLabel('Kam'),
                              _WeekdayLabel('Jum'),
                              _WeekdayLabel('Sab'),
                              _WeekdayLabel('Min'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildHeatmap(monthCounts),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              const Text(
                                'Sedikit',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF71847B),
                                ),
                              ),
                              const SizedBox(width: 8),
                              for (var count = 0; count <= 5; count++)
                                Container(
                                  width: 13,
                                  height: 13,
                                  margin: const EdgeInsets.only(right: 3),
                                  decoration: BoxDecoration(
                                    color: _heatColor(count),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              const Text(
                                'Banyak',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF71847B),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required String title,
    required String value,
    required String detail,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF047857)),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: Color(0xFF173B30),
              ),
            ),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              detail,
              style: const TextStyle(fontSize: 11, color: Color(0xFF71847B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadges() {
    const milestones = [1, 7, 30];
    final titles = ['Mulai Konsisten', 'Istiqamah', 'Bintang Ibadah'];
    final icons = [
      Icons.wb_sunny_rounded,
      Icons.local_fire_department_rounded,
      Icons.workspace_premium_rounded,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pencapaian',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(milestones.length, (index) {
                final unlocked = _streak >= milestones[index];
                return Chip(
                  avatar: Icon(
                    icons[index],
                    size: 18,
                    color: unlocked ? const Color(0xFF047857) : Colors.grey,
                  ),
                  label: Text(titles[index]),
                  backgroundColor: unlocked
                      ? const Color(0xFFE9F5EF)
                      : const Color(0xFFF2F4F3),
                  side: BorderSide.none,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChart() {
    final start = _today.subtract(Duration(days: _rangeDays - 1));
    final statsByDate = {for (final item in _trend) item.date: item.completed};
    final values = List.generate(_rangeDays, (index) {
      final date = start.add(Duration(days: index));
      final key = DateFormat('yyyy-MM-dd').format(date);
      return (date, statsByDate[key] ?? 0);
    });
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: 5,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= values.length) {
                  return const SizedBox.shrink();
                }
                final show = _rangeDays == 7 || index % 5 == 0;
                return Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    show
                        ? DateFormat(
                            _rangeDays == 7 ? 'EEE' : 'd',
                            'id_ID',
                          ).format(values[index].$1)
                        : '',
                    style: const TextStyle(fontSize: 9),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var index = 0; index < values.length; index++)
            BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: values[index].$2.toDouble(),
                  color: const Color(0xFF0F9B78),
                  width: _rangeDays == 7 ? 18 : 7,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildHeatmap(Map<String, int> values) {
    final firstOfMonth = DateTime(_today.year, _today.month);
    final daysInMonth = DateTime(_today.year, _today.month + 1, 0).day;
    final leading = firstOfMonth.weekday - 1;
    final weeks = ((leading + daysInMonth + 6) / 7).floor();
    return Column(
      children: List.generate(weeks, (week) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (weekday) {
              final day = week * 7 + weekday - leading + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox(width: 30, height: 30);
              }
              final key =
                  '${_today.year.toString().padLeft(4, '0')}-'
                  '${_today.month.toString().padLeft(2, '0')}-'
                  '${day.toString().padLeft(2, '0')}';
              final count = values[key] ?? 0;
              return Tooltip(
                message: '$day: $count dari 5 sholat',
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _heatColor(count),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 10,
                      color: count >= 4
                          ? Colors.white
                          : const Color(0xFF456158),
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Color _heatColor(int completed) {
    const colors = [
      Color(0xFFEAF1ED),
      Color(0xFFC9E8D8),
      Color(0xFF91D5B4),
      Color(0xFF4DB68B),
      Color(0xFF16845D),
      Color(0xFF075C40),
    ];
    return colors[completed.clamp(0, 5)];
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 30,
    child: Center(
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, color: Color(0xFF71847B)),
      ),
    ),
  );
}
