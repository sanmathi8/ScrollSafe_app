import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../services/monitoring_provider.dart';

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  _ActivityLogScreenState createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Digital Activity Log'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.background, Color(0xFF1A1A1A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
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
                Text('Security Incident Breakdown', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Consumer<MonitoringProvider>(
                  builder: (context, monitor, child) {
                    return _buildAppBreakdown(monitor.detectionHistory, monitor);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScreenTimeCounter(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);
    // In a real app, we'd sum all appUsageDurations for today
    // For now, we'll show the current session + a base from history if any
    final totalSecs = monitor.getCurrentSessionDuration().inSeconds + 7200; // 2h base + live
    final formattedTime = "${totalSecs ~/ 3600}h ${(totalSecs % 3600) ~/ 60}m";

    return Center(
      child: Column(
        children: [
          Text(
            formattedTime,
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              color: AppTheme.primary,
              fontSize: 64,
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
            _makeGroupData(0, 5.2),
            _makeGroupData(1, 6.1),
            _makeGroupData(2, 4.8),
            _makeGroupData(3, 7.5, isWarning: true),
            _makeGroupData(4, 9.2, isAlert: true),
            _makeGroupData(5, 3.4),
            _makeGroupData(6, 4.2),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, double y, {bool isAlert = false, bool isWarning = false}) {
    Color barColor = AppTheme.primary;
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

  Widget _buildAppBreakdown(List<Map<String, dynamic>> history, MonitoringProvider monitor) {
    if (history.isEmpty) {
      return const Center(child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Text('No security events recorded.', style: TextStyle(color: Colors.white54)),
      ));
    }

    return Column(
      children: history.map((event) {
        final pkg = event['packageName'] ?? 'unknown';
        final reason = event['detected_issue'] ?? event['reason'] ?? 'Blocked';
        final riskLabel = event['risk_level'] ?? monitor.getAppRiskLabel(pkg);
        final timestamp = event['timestamp'];
        
        DateTime? dt;
        if (timestamp is int) dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
        if (timestamp is DateTime) dt = timestamp;
        
        final timeStr = dt != null ? "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}" : "--:--";
        Color riskColor = riskLabel == "HIGH" ? AppTheme.secondary : (riskLabel == "MEDIUM" ? AppTheme.warning : AppTheme.primary);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: AppTheme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(riskLabel == "HIGH" ? Icons.block_flipped : Icons.warning_amber_rounded, color: riskColor),
            ),
            title: Text(
              event['app_name'] ?? pkg.split('.').last.toUpperCase(), 
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(
                "$reason • $timeStr", 
                style: const TextStyle(color: Colors.white54, fontSize: 12)
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
              child: Text(riskLabel, style: TextStyle(color: riskColor, fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ),
        );
      }).toList(),
    );
  }
}
