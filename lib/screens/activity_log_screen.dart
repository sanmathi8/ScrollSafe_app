import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:async';
import 'dart:math';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../services/monitoring_provider.dart';

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({Key? key}) : super(key: key);

  @override
  _ActivityLogScreenState createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  Timer? _clockTimer;
  int _secondsPassed = 20520; // Starts at ~5h 42m

  final List<double> _weeklyData = [];

  @override
  void initState() {
    super.initState();
    _generateRandomWeek();
    _startClock();
  }

  void _generateRandomWeek() {
    final rand = Random();
    for (int i = 0; i < 7; i++) {
       // Generate random hours between 2 and 9
      _weeklyData.add(rand.nextDouble() * 7 + 2);
    }
  }

  void _startClock() {
    // Tick every minute in real life, but we will tick every second for demo purposes
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsPassed += 60; // advance a minute per second for fast simulation
        });
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  String get _formattedTime {
    int h = _secondsPassed ~/ 3600;
    int m = (_secondsPassed % 3600) ~/ 60;
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Digital Activity Log'),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildScreenTimeCounter(context),
              const SizedBox(height: 32),
              Text('Weekly Pulse', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              _buildWeeklyChart(),
              const SizedBox(height: 32),
              Text('App Breakdown', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Consumer<MonitoringProvider>(
                builder: (context, monitor, child) {
                  return _buildAppBreakdown(monitor.detectionHistory);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScreenTimeCounter(BuildContext context) {
    return Center(
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(
              _formattedTime,
              key: ValueKey(_formattedTime),
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: AppTheme.primary,
                fontSize: 64,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text('Total Screen Time Today', style: TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildWeeklyChart() {
    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: 10,
          barTouchData: BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (double value, TitleMeta meta) {
                  const style = TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12);
                  String text;
                  switch (value.toInt()) {
                    case 0: text = 'Mon'; break;
                    case 1: text = 'Tue'; break;
                    case 2: text = 'Wed'; break;
                    case 3: text = 'Thu'; break;
                    case 4: text = 'Fri'; break;
                    case 5: text = 'Sat'; break;
                    case 6: text = 'Sun'; break;
                    default: text = ''; break;
                  }
                  return SideTitleWidget(meta: meta, child: Text(text, style: style));
                },
              ),
            ),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barGroups: [
            _makeGroupData(0, _weeklyData.isNotEmpty ? _weeklyData[0] : 5),
            _makeGroupData(1, _weeklyData.isNotEmpty ? _weeklyData[1] : 6),
            _makeGroupData(2, _weeklyData.isNotEmpty ? _weeklyData[2] : 4),
            _makeGroupData(3, _weeklyData.isNotEmpty ? _weeklyData[3] : 7.5, isWarning: true),
            _makeGroupData(4, _weeklyData.isNotEmpty ? _weeklyData[4] : 9, isAlert: true),
            _makeGroupData(5, _weeklyData.isNotEmpty ? _weeklyData[5] : 3),
            _makeGroupData(6, _weeklyData.isNotEmpty ? _weeklyData[6] : 5),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, double y, {bool isAlert = false, bool isWarning = false}) {
    Color barColor = AppTheme.primary;
    if (y > 8.0) isAlert = true;
    if (y > 6.0 && y <= 8.0) isWarning = true;

    if (isAlert) barColor = AppTheme.secondary;
    if (isWarning) barColor = AppTheme.warning;

    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: barColor,
          width: 16,
          borderRadius: BorderRadius.circular(4),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: 10,
            color: Colors.white10,
          ),
        ),
      ],
    );
  }

  Widget _buildAppBreakdown(List<Map<String, dynamic>> history) {
    if (history.isEmpty) {
      return const Center(child: Text('No applications detected yet.', style: TextStyle(color: Colors.white54)));
    }

    final uniqueApps = <String, Map<String, dynamic>>{};
    for (var log in history) {
      String name = log['app_name'];
      if (!uniqueApps.containsKey(name) || log['risk_level'] == 'High') {
        uniqueApps[name] = log;
      }
    }

    return Column(
      children: uniqueApps.values.take(10).map((app) {
        Color riskColor = AppTheme.primary;
        if (app['risk_level'] == 'High') riskColor = AppTheme.secondary;
        if (app['risk_level'] == 'Medium') riskColor = AppTheme.warning;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: AppTheme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(Icons.smartphone, color: riskColor),
            title: Text(app['app_name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            subtitle: Text('Status: ${app['action']}', style: const TextStyle(color: Colors.white70)),
            trailing: Chip(
              label: Text(app['risk_level'] as String, style: const TextStyle(color: Colors.white, fontSize: 12)),
              backgroundColor: riskColor.withOpacity(0.3),
              side: BorderSide(color: riskColor),
            ),
          ),
        );
      }).toList(),
    );
  }
}
