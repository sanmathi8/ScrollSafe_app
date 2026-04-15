import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/tracking_service.dart';
import '../theme/app_theme.dart';
import 'dart:convert';

class AppSelectorScreen extends StatefulWidget {
  const AppSelectorScreen({Key? key}) : super(key: key);

  @override
  _AppSelectorScreenState createState() => _AppSelectorScreenState();
}

class _AppSelectorScreenState extends State<AppSelectorScreen> {
  final TrackingService _trackingService = TrackingService();
  List<Map<String, String>> _installedApps = [];
  List<Map<String, String>> _filteredApps = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchApps();
  }

  Future<void> _fetchApps() async {
    setState(() => _isLoading = true);
    try {
      final apps = await _trackingService.getInstalledApps();
      setState(() {
        _installedApps = apps;
        _filteredApps = apps;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching apps: $e');
      setState(() => _isLoading = false);
    }
  }

  void _filterApps(String query) {
    setState(() {
      _searchQuery = query;
      _filteredApps = _installedApps
          .where((app) =>
              (app['name']?.toLowerCase().contains(query.toLowerCase()) ?? false) ||
              (app['package']?.toLowerCase().contains(query.toLowerCase()) ?? false))
          .toList();
    });
  }

  bool _isSystemCore(String? package) {
    if (package == null) return false;
    final core = [
      'com.android.settings',
      'com.android.dialer',
      'com.google.android.dialer',
      'com.android.contacts',
      'com.android.mms',
      'com.google.android.apps.messaging',
      'com.android.chrome',
      'com.android.calculator2',
      'com.google.android.calculator',
      'com.android.camera',
      'com.google.android.GoogleCamera'
    ];
    return core.contains(package);
  }

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);
    
    final systemApps = _filteredApps.where((app) => _isSystemCore(app['package'])).toList();
    final otherApps = _filteredApps.where((app) => !_isSystemCore(app['package'])).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Safety Selection'),
        actions: [
          if (!monitor.isSetupComplete)
            TextButton(
              onPressed: () => monitor.setSetupComplete(true),
              child: const Text('FINISH SETUP', style: TextStyle(color: Color(0xFF00FFB2), fontWeight: FontWeight.bold)),
            ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchApps),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: _filterApps,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search apps...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppTheme.cardColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    children: [
                      if (systemApps.isNotEmpty) ...[
                        _buildHeader('SYSTEM CORE (Recommended)'),
                        ...systemApps.map((app) => _buildAppTile(app, monitor)),
                      ],
                      if (otherApps.isNotEmpty) ...[
                        _buildHeader('INSTALLED APPS'),
                        ...otherApps.map((app) => _buildAppTile(app, monitor)),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(title, style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.2)),
    );
  }

  Widget _buildAppTile(Map<String, String> app, MonitoringProvider monitor) {
    final packageName = app['package'] ?? '';
    final isAllowed = monitor.allowedApps.contains(packageName);
    final iconBase64 = app['icon'];
    
    return CheckboxListTile(
      title: Text(app['name'] ?? 'Unknown', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(packageName, style: const TextStyle(color: Colors.white24, fontSize: 10)),
      value: isAllowed,
      activeColor: AppTheme.primary,
      onChanged: (val) => monitor.toggleAppAllowance(packageName),
      secondary: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isAllowed ? AppTheme.primary.withOpacity(0.1) : Colors.white10,
          borderRadius: BorderRadius.circular(8),
          image: (iconBase64 != null && iconBase64.isNotEmpty)
              ? DecorationImage(image: MemoryImage(base64Decode(iconBase64)), fit: BoxFit.cover)
              : null,
        ),
        child: (iconBase64 == null || iconBase64.isEmpty)
            ? Icon(
                _isSystemCore(packageName) ? Icons.shield_rounded : Icons.android,
                color: isAllowed ? AppTheme.primary : Colors.white10,
              )
            : null,
      ),
    );
  }
}
