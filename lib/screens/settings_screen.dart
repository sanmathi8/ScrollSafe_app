import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../services/tracking_service.dart';
import '../services/monitoring_provider.dart';
import 'parent_login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with AutomaticKeepAliveClientMixin {
  bool _aiScanEnabled = true;
  bool _realTimeAlerts = true;
  bool _autoBlocking = false;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('System Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildSectionHeader('Parent Control Mode'),
          Consumer<MonitoringProvider>(
            builder: (context, monitor, child) {
              return _buildSwitchTile(
                title: 'Monitoring Mode: ${monitor.isMonitoringEnabled ? 'ON' : 'OFF'}',
                subtitle: 'Enable or disable complete background AI screen scanning and tracking.',
                value: monitor.isMonitoringEnabled,
                onChanged: (val) => monitor.setMonitoring(val),
              );
            },
          ),
          _buildSwitchTile(
            title: 'Real-time Alerts',
            subtitle: 'Notify parent immediately upon detecting High Risk activities.',
            value: _realTimeAlerts,
            onChanged: (val) => setState(() => _realTimeAlerts = val),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Protective Actions'),
          _buildSwitchTile(
            title: 'Auto-Blocking',
            subtitle: 'Automatically block apps or redirect to home screen if Unsafe content is detected.',
            value: _autoBlocking,
            onChanged: (val) => setState(() => _autoBlocking = val),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Device Permissions'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Manage Tracking Permissions', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            subtitle: const Text('Explicitly open Android Settings to grant or revoke deep system usage access.', style: TextStyle(color: Colors.white54)),
            trailing: const Icon(Icons.arrow_forward_ios, color: AppTheme.primary, size: 16),
            onTap: () async {
              final trackingService = TrackingService();
              await trackingService.requestUsagePermission();
            },
          ),
          const SizedBox(height: 32),
          Center(
            child: ElevatedButton.icon(
              onPressed: () async {
                await AuthService().signOut();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const ParentLoginScreen()),
                    (route) => false,
                  );
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Logout / Disconnect Device'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cardColor,
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Text(
        title,
        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 14),
      ),
    );
  }

  Widget _buildSwitchTile({required String title, required String subtitle, required bool value, required ValueChanged<bool> onChanged}) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54)),
      value: value,
      onChanged: onChanged,
      activeColor: AppTheme.primary,
      contentPadding: EdgeInsets.zero,
    );
  }
}
