import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';
import '../services/tracking_service.dart';
import '../services/monitoring_provider.dart';
import '../services/api_client.dart';
import 'blocked_overlay_screen.dart';

class CommanderDashboard extends StatefulWidget {
  const CommanderDashboard({Key? key}) : super(key: key);

  @override
  _CommanderDashboardState createState() => _CommanderDashboardState();
}

class _CommanderDashboardState extends State<CommanderDashboard> {
  Timer? _simulationTimer;
  String _currentRisk = 'SAFE';
  Color _currentRiskColor = AppTheme.primary;
  String _riskSubtitle = 'All systems nominal';

  List<Map<String, dynamic>> _activeApps = [];
  final TrackingService _trackingService = TrackingService();

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndStart();
  }

  Future<void> _checkPermissionsAndStart() async {
    bool hasPermission = await _trackingService.checkUsagePermission();
    if (!hasPermission) {
      await _trackingService.requestUsagePermission();
    }
    _startNativeTracking();
  }

  void _startNativeTracking() {
    _refreshRiskState();

    _simulationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted) return;
      
      final monitor = Provider.of<MonitoringProvider>(context, listen: false);
      if (!monitor.isMonitoringEnabled) {
         setState(() {
           _currentRisk = 'INACTIVE';
           _currentRiskColor = Colors.grey;
           _riskSubtitle = 'Parent Control Mode is OFF';
         });
         return;
      }
      
      bool hasPermission = await _trackingService.checkUsagePermission();
      if (!hasPermission) {
         setState(() {
           _currentRisk = 'SYSTEM LOCKED';
           _currentRiskColor = Colors.grey;
           _riskSubtitle = 'Awaiting Android Settings Permission...';
         });
         return;
      }

      String rawPackage = await _trackingService.getTopApp();
      if (rawPackage == 'unknown' || rawPackage.isEmpty) return;

      Map<String, dynamic> detectedApp = _parsePackageName(rawPackage);

      try {
        final response = await ApiClient.postMultipart('/api/scan', {
           'app_name': detectedApp['name'],
        });

        if (response.statusCode == 200) {
           final Map<String, dynamic> result = jsonDecode(response.body);
           monitor.addScanResult(result);
           
           detectedApp['risk'] = result['risk_level'];
           if (result['risk_level'] == 'High') detectedApp['color'] = AppTheme.secondary;
           else if (result['risk_level'] == 'Medium') detectedApp['color'] = AppTheme.warning;
           else detectedApp['color'] = AppTheme.primary;

           if (result['action'] == 'Blocked' && mounted) {
             // Force Android back to the Home Screen (minimizes Instagram/evil app immediately)
             _trackingService.goToHome();
             
             Navigator.of(context).push(MaterialPageRoute(
               builder: (_) => BlockedOverlayScreen(
                 appName: result['app_name'], 
                 detectedIssue: result['detected_issue']
               )
             ));
           }
        }
      } catch (e) {
         print("Backend Simulation Error: $e");
      }

      setState(() {
        if (_activeApps.isEmpty || _activeApps.first['name'] != detectedApp['name']) {
           _activeApps.insert(0, detectedApp);
           if (_activeApps.length > 10) _activeApps.removeLast();
        } else {
           _activeApps[0] = detectedApp;
        }
        _refreshRiskState();
      });
    });
  }

  Map<String, dynamic> _parsePackageName(String packageName) {
    String p = packageName.toLowerCase();
    if (p.contains('whatsapp')) {
      return {'name': 'WhatsApp', 'risk': 'Low', 'color': AppTheme.primary};
    } else if (p.contains('instagram')) {
      return {'name': 'Instagram', 'risk': 'Medium', 'color': AppTheme.warning};
    } else if (p.contains('facebook') || p.contains('katana')) {
      return {'name': 'Facebook', 'risk': 'Medium', 'color': AppTheme.warning};
    } else if (p.contains('youtube')) {
      return {'name': 'YouTube', 'risk': 'Low', 'color': AppTheme.primary};
    } else if (p.contains('chrome')) {
      return {'name': 'Chrome Browser', 'risk': 'Low', 'color': AppTheme.primary};
    } else if (p.contains('scrollsafe')) {
       return {'name': 'ScrollSafe Dashboard', 'risk': 'Low', 'color': AppTheme.primary};
    } else if (p.contains('launcher') || p.contains('home')) {
      return {'name': 'Home Screen', 'risk': 'Low', 'color': AppTheme.primary};
    } else {
      List<String> parts = packageName.split('.');
      String name = parts.isNotEmpty ? parts.last : 'Unknown App';
      name = name.isNotEmpty ? '${name[0].toUpperCase()}${name.substring(1)}' : 'App';
      return {'name': name, 'risk': 'Unknown Threat', 'color': AppTheme.secondary};
    }
  }

  void _refreshRiskState() {
    if (_activeApps.isEmpty) return;
    
    // Risk is driven by the currently highlighted top app at index 0
    Map<String, dynamic> topApp = _activeApps.first;
    
    if (topApp['risk'] == 'Unknown Threat' || topApp['risk'] == 'High') {
      _currentRisk = 'DANGER';
      _currentRiskColor = AppTheme.secondary;
      _riskSubtitle = '${topApp['name']} triggered a high alert override.';
    } else if (topApp['risk'] == 'Medium') {
      _currentRisk = 'WARNING';
      _currentRiskColor = AppTheme.warning;
      _riskSubtitle = 'Elevated threats continuously monitored.';
    } else {
      _currentRisk = 'SAFE';
      _currentRiskColor = AppTheme.primary;
      _riskSubtitle = 'Currently monitoring ${topApp['name']}';
    }
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Commander Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          )
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: const Duration(seconds: 1),
                child: _buildRiskGauge(key: ValueKey(_currentRisk)),
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Live Monitoring', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                  )
                ],
              ),
              const SizedBox(height: 16),
              Expanded(child: _buildAppList()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRiskGauge({Key? key}) {
    return Center(
      child: Container(
        key: key,
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.cardColor,
          boxShadow: [
            BoxShadow(
              color: _currentRiskColor.withOpacity(0.4),
              blurRadius: 30,
              spreadRadius: 8,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _currentRisk == 'SAFE' ? Icons.security : Icons.warning_amber_rounded, 
              size: 48, 
              color: _currentRiskColor
            ),
            const SizedBox(height: 8),
            Text(
              _currentRisk,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: _currentRiskColor,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                _riskSubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.7),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppList() {
    return ListView.builder(
      itemCount: _activeApps.length,
      itemBuilder: (context, index) {
        final app = _activeApps[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(Icons.phone_android, color: app['color']),
            title: Text(app['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Risk Level: ${app['risk']}'),
            trailing: IconButton(
              icon: Icon(Icons.block, color: AppTheme.secondary.withOpacity(0.8)),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Security Override: Blocked ${app['name']}'),
                    backgroundColor: AppTheme.secondary,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
