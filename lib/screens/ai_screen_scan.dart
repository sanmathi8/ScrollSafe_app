import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../services/monitoring_provider.dart';

class AiScreenScanView extends StatefulWidget {
  const AiScreenScanView({Key? key}) : super(key: key);

  @override
  _AiScreenScanViewState createState() => _AiScreenScanViewState();
}

class _AiScreenScanViewState extends State<AiScreenScanView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live AI Scan'),
      ),
      body: Consumer<MonitoringProvider>(
        builder: (context, monitor, child) {
          if (!monitor.isMonitoringEnabled) {
            return const Center(
              child: Text(
                'Parent Control Mode is OFF.\nNo scans active.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 18),
              ),
            );
          }

          final latest = monitor.lastScanResult;
          bool isThreat = latest != null && (latest['risk_level'] == 'High' || latest['risk_level'] == 'Medium');
          bool hasData = latest != null;

          return Stack(
            children: [
              // Simulated Screen feed
              Container(
                color: Colors.black87,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!isThreat)
                        const SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(color: Colors.white24, strokeWidth: 2),
                        ),
                      const SizedBox(height: 16),
                      if (!hasData)
                        const Text(
                          'Scanning background frames...',
                          style: TextStyle(color: Colors.white54, fontSize: 14),
                        )
                      else if (isThreat)
                        Column(
                          children: [
                            Text(
                              '⚠️ Toxic content detected',
                              style: TextStyle(
                                color: AppTheme.secondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 24,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('Risk Level: ${latest['risk_level']}', style: const TextStyle(color: Colors.white, fontSize: 16)),
                            Text('Toxicity: ${latest['risk_score']}%', style: const TextStyle(color: Colors.white, fontSize: 16)),
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                'Detected Issue: ${latest['detected_issue']}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                            ),
                          ],
                        )
                      else
                        const Text(
                          '✅ No harmful content detected',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Bounding Box Overlay if Threat
              if (isThreat)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.3,
                  left: 50,
                  right: 50,
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.secondary, width: 3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        color: AppTheme.secondary,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(
                          'AI LOCK: ${latest['text_result']}',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ),
              // Bottom Interception Log
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: 300,
                  decoration: BoxDecoration(
                    color: AppTheme.cardColor.withOpacity(0.95),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Detection Log', style: Theme.of(context).textTheme.titleLarge),
                            Icon(Icons.monitor_heart, color: isThreat ? AppTheme.secondary : AppTheme.primary),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: monitor.detectionHistory.length,
                          itemBuilder: (context, index) {
                            final log = monitor.detectionHistory[index];
                            final threadColor = log['risk_level'] == 'High' 
                                ? AppTheme.secondary 
                                : log['risk_level'] == 'Medium' 
                                    ? AppTheme.warning 
                                    : AppTheme.primary;
                                    
                            return _buildLogEntry(
                              'App: ${log['app_name']} [Score: ${log['risk_score']}]',
                              '${log['risk_level']} - ${log['detected_issue']}',
                              threadColor,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              )
            ],
          );
        },
      ),
    );
  }

  Widget _buildLogEntry(String title, String subtitle, Color indicatorColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: indicatorColor,
              boxShadow: [
                BoxShadow(color: indicatorColor.withOpacity(0.5), blurRadius: 8),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.white70)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
