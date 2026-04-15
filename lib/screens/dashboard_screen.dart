import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/monitoring_provider.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool isWeeklyView = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer<MonitoringProvider>(
        builder: (context, monitor, _) {
          return CustomScrollView(
            slivers: [
              _buildHeader(monitor),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildToggle(),
                      const SizedBox(height: 24),
                      _buildSummaryCards(monitor),
                      const SizedBox(height: 32),
                      _buildUsageChart(monitor),
                      const SizedBox(height: 32),
                      _buildSafetyRatio(monitor),
                      const SizedBox(height: 32),
                      _buildTrendChart(monitor),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(MonitoringProvider monitor) {
    return SliverAppBar(
      expandedHeight: 120,
      backgroundColor: Colors.black,
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          'DASHBOARD',
          style: TextStyle(
            color: Colors.yellow[700],
            letterSpacing: 4,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
    );
  }

  Widget _buildToggle() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _toggleItem('TODAY', !isWeeklyView),
          _toggleItem('THIS WEEK', isWeeklyView),
        ],
      ),
    );
  }

  Widget _toggleItem(String label, bool active) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => isWeeklyView = label == 'THIS WEEK'),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: active ? Colors.yellow[700] : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? Colors.black : Colors.white60,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards(MonitoringProvider monitor) {
    final totalMin = monitor.appUsageMinutes.values.fold(0, (a, b) => a + b);
    
    return Row(
      children: [
        _statCard('TOTAL TIME', '${totalMin}m', Icons.timer),
        const SizedBox(width: 16),
        _statCard('SAFETY SCORE', '${monitor.currentRiskScore.toInt()}%', Icons.security),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.yellow[700], size: 20),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }

  Widget _buildUsageChart(MonitoringProvider monitor) {
    final sortedApps = monitor.recentAppPackages.take(5).toList();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('APP BREAKDOWN (MIN)', style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 2)),
        const SizedBox(height: 20),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      if (value.toInt() >= sortedApps.length) return const Text('');
                      String name = sortedApps[value.toInt()].split('.').last;
                      return Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(name.substring(0, name.length > 5 ? 5 : name.length).toUpperCase(), 
                          style: const TextStyle(color: Colors.white54, fontSize: 8)),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(sortedApps.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: monitor.getUsage(sortedApps[index]).toDouble(),
                      color: Colors.yellow[700],
                      width: 16,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSafetyRatio(MonitoringProvider monitor) {
    final unsafe = monitor.currentRiskScore;
    final safe = 100 - unsafe;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('SAFETY HEALTH RATIO', style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 2)),
        const SizedBox(height: 20),
        Row(
          children: [
            SizedBox(
              width: 150,
              height: 150,
              child: PieChart(
                PieChartData(
                  sections: [
                    PieChartSectionData(value: safe, color: Colors.greenAccent, radius: 20, showTitle: false),
                    PieChartSectionData(value: unsafe, color: Colors.redAccent, radius: 25, showTitle: false),
                  ],
                  centerSpaceRadius: 40,
                ),
              ),
            ),
            const SizedBox(width: 40),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _legendItem('SAFE CONTENT', Colors.greenAccent),
                const SizedBox(height: 12),
                _legendItem('UNSAFE THREATS', Colors.redAccent),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildTrendChart(MonitoringProvider monitor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('DANGER SCORE TREND', style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 2)),
        const SizedBox(height: 20),
        Container(
          height: 180,
          padding: const EdgeInsets.only(right: 20, top: 20),
          child: LineChart(
            LineChartData(
              gridData: const FlGridData(show: false),
              titlesData: const FlTitlesData(show: false),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    const FlSpot(0, 10),
                    const FlSpot(1, 15),
                    const FlSpot(2, 8),
                    const FlSpot(3, 25),
                    const FlSpot(4, 30),
                    const FlSpot(5, 20),
                    FlSpot(6, monitor.currentRiskScore),
                  ],
                  isCurved: true,
                  color: Colors.yellow[700],
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: Colors.yellow[700]!.withOpacity(0.1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
