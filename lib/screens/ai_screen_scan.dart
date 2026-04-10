import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import '../theme/app_theme.dart';

class AiScreenScanView extends StatefulWidget {
  const AiScreenScanView({Key? key}) : super(key: key);

  @override
  _AiScreenScanViewState createState() => _AiScreenScanViewState();
}

class _AiScreenScanViewState extends State<AiScreenScanView> {
  Timer? _scanTimer;
  final ScrollController _scrollController = ScrollController();
  
  final List<Map<String, dynamic>> _logs = [
    {'title': 'Scanner Initiated', 'subtitle': 'Connecting to background projection service...', 'color': AppTheme.primary},
  ];

  final List<String> _simulatedScrapes = [
    'User opened messaging application.',
    'Typing detected in text field...',
    'Analyzing visible image hash...',
    'Sys: Memory buffer flushed.',
  ];

  String _centerStatus = 'Scanning background frame...';
  bool _isThreatActive = false;

  @override
  void initState() {
    super.initState();
    _startAiSimulation();
  }

  void _startAiSimulation() {
    _scanTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!mounted) return;
      
      final random = Random();
      bool generateThreat = random.nextInt(10) > 7; // 20% chance of threat

      setState(() {
        if (generateThreat) {
          _isThreatActive = true;
          _centerStatus = 'THREAT LOCKED';
          _logs.insert(0, {
            'title': 'Toxic Sentiment Detected',
            'subtitle': 'NLP Flag: High toxicity score in text input.',
            'color': AppTheme.secondary,
          });
        } else {
          _isThreatActive = false;
          _centerStatus = 'Scanning background frame...';
          String standardLog = _simulatedScrapes[random.nextInt(_simulatedScrapes.length)];
          _logs.insert(0, {
            'title': 'Safe Activity',
            'subtitle': standardLog,
            'color': AppTheme.primary,
          });
        }
        
        // Keep memory low
        if (_logs.length > 20) {
          _logs.removeLast();
        }
      });
    });
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live AI Scan'),
      ),
      body: Stack(
        children: [
          // Simulated Screen feed
          Container(
            color: Colors.black87,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!_isThreatActive)
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(color: Colors.white24, strokeWidth: 2),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    _centerStatus,
                    style: TextStyle(
                      color: _isThreatActive ? AppTheme.secondary : Colors.white54,
                      fontWeight: _isThreatActive ? FontWeight.bold : FontWeight.normal,
                      fontSize: _isThreatActive ? 24 : 14,
                      letterSpacing: _isThreatActive ? 4 : 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bounding Box Overlay if Threat
          if (_isThreatActive)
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
                    child: const Text(
                      'AI LOCK: NLP Violation (98%)',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
                        Text('Interception Log', style: Theme.of(context).textTheme.titleLarge),
                        Icon(Icons.monitor_heart, color: _isThreatActive ? AppTheme.secondary : AppTheme.primary),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _logs.length,
                      itemBuilder: (context, index) {
                        final log = _logs[index];
                        return _buildLogEntry(
                          log['title'] as String,
                          log['subtitle'] as String,
                          log['color'] as Color,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          )
        ],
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
