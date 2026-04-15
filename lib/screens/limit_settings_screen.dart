import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/tracking_service.dart';
import '../theme/app_theme.dart';

class LimitSettingsScreen extends StatefulWidget {
  const LimitSettingsScreen({super.key});

  @override
  _LimitSettingsScreenState createState() => _LimitSettingsScreenState();
}

class _LimitSettingsScreenState extends State<LimitSettingsScreen> {
  final TrackingService _trackingService = TrackingService();
  List<Map<String, String>> _apps = [];
  bool _isLoading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    final apps = await _trackingService.getInstalledApps();
    if (mounted) {
      setState(() {
        _apps = apps;
        _isLoading = false;
      });
    }
  }

  void _showLimitDialog(String packageName, String appName, MonitoringProvider monitor) {
    int currentLimit = monitor.getLimit(packageName) ?? 60;
    final controller = TextEditingController(text: currentLimit.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: Text('Limit for $appName', style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Set daily usage limit in minutes:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                suffixText: 'mins',
                hintText: 'e.g. 120',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              monitor.removeAppLimit(packageName);
              Navigator.pop(context);
            }, 
            child: const Text('REMOVE LIMIT', style: TextStyle(color: Colors.red))
          ),
          ElevatedButton(
            onPressed: () {
              final val = int.tryParse(controller.text);
              if (val != null && val > 0) {
                monitor.setAppLimit(packageName, val);
              }
              Navigator.pop(context);
            },
            child: const Text('SET LIMIT'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);
    final filtered = _apps.where((app) => 
      (app['name']?.toLowerCase().contains(_search.toLowerCase()) ?? false) ||
      (app['package']?.toLowerCase().contains(_search.toLowerCase()) ?? false)
    ).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('App Time Limits')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (val) => setState(() => _search = val),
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
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final app = filtered[index];
                    final pkg = app['package']!;
                    final limit = monitor.getLimit(pkg);
                    final usage = monitor.getUsage(pkg);

                    return ListTile(
                      leading: Icon(
                        limit != null ? Icons.timer : Icons.timer_off_outlined,
                        color: limit != null ? AppTheme.primary : Colors.white24,
                      ),
                      title: Text(app['name']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        limit != null ? 'Used: $usage / $limit mins' : 'No limit set',
                        style: TextStyle(color: limit != null ? AppTheme.primary.withValues(alpha: 0.7) : Colors.white38, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: Colors.white24),
                      onTap: () => _showLimitDialog(pkg, app['name']!, monitor),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
