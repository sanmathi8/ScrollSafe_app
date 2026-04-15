import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../theme/app_theme.dart';

class AnalyticsDashboard extends StatelessWidget {
  const AnalyticsDashboard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);
    final usageMap = monitor.appUsageMinutes;
    
    // Calculate Top 5 Apps
    final sortedApps = usageMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topApps = sortedApps.take(5).toList();

    // Calculate Weekly Total
    int totalWeek = 0;
    for (var day in monitor.weeklyHistory) {
      for (var val in day.values) {
        totalWeek += val as int;
      }
    }
    int totalToday = usageMap.values.fold(0, (sum, val) => sum + val);

    return Scaffold(
      appBar: AppBar(title: const Text('Parent Intelligence')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0D0E15), Color(0xFF1A1A1A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMetricSummary(totalToday, totalWeek),
              const SizedBox(height: 24),
              const Text('Top Usage by App', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _GlassCard(
                child: Column(
                  children: topApps.isEmpty 
                    ? [const Text('No usage data yet', style: TextStyle(color: Colors.white24))]
                    : topApps.map((entry) => _buildAppRow(entry.key, entry.value, monitor.getLimit(entry.key))).toList(),
                ),
              ),
              const SizedBox(height: 24),
              const Text('Trend Detection', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _buildTrendCard(totalToday, totalWeek),
              const SizedBox(height: 24),
              const Text('Weekly Comparison', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _GlassCard(
                child: SizedBox(
                  height: 150,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: monitor.weeklyHistory.isEmpty
                        ? [const Text('Collecting data...', style: TextStyle(color: Colors.white24))]
                        : monitor.weeklyHistory.reversed.take(7).map((day) {
                            int daySum = day.values.fold(0, (s, v) => s + v);
                            return _buildBarItem(daySum);
                          }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricSummary(int today, int week) {
    return _GlassCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildSummaryCol('TODAY', '$today', 'mins'),
          Container(width: 1, height: 40, color: Colors.white10),
          _buildSummaryCol('WEEKLY AVG', '${week ~/ (week > 0 ? 7 : 1)}', 'mins'),
          Container(width: 1, height: 40, color: Colors.white10),
          _buildSummaryCol('STATUS', 'STABLE', 'Security'),
        ],
      ),
    );
  }

  Widget _buildSummaryCol(String label, String val, String sub) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(val, style: const TextStyle(color: AppTheme.primary, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(sub, style: const TextStyle(color: Colors.white24, fontSize: 10)),
      ],
    );
  }

  Widget _buildAppRow(String pkg, int mins, int? limit) {
    double progress = limit != null ? (mins / limit).clamp(0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(pkg.split('.').last.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              Text('$mins mins', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress > 0 ? progress : 0.05,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              color: progress > 0.8 ? Colors.redAccent : AppTheme.primary,
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendCard(int today, int week) {
    bool increasing = today > (week / 7);
    return _GlassCard(
      child: Row(
        children: [
          Icon(increasing ? Icons.trending_up : Icons.trending_down, color: increasing ? Colors.orange : Colors.green),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  increasing ? 'High Usage Pattern Detected' : 'Usage is within normal limits',
                  style: TextStyle(color: increasing ? Colors.orange : Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                Text(
                  increasing ? 'Usage is 15% above weekly average.' : 'Digital wellness looks healthy today.',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarItem(int value) {
    double height = (value / 500 * 100).clamp(10, 100);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          width: 20,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.3)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 8),
        Container(width: 4, height: 4, decoration: const BoxDecoration(color: Colors.white10, shape: BoxShape.circle)),
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: child,
        ),
      ),
    );
  }
}
