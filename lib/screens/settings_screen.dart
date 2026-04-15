import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../services/tracking_service.dart';
import '../services/monitoring_provider.dart';
import '../services/logging_service.dart';
import 'parent_login_screen.dart';
import 'transparency_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with AutomaticKeepAliveClientMixin {
  final AuthService _authService = AuthService();
  bool _realTimeAlerts = true;

  @override
  bool get wantKeepAlive => true;

  Future<void> _showChangePasswordDialog() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool isSaving = false;
    String? dialogError;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.cardColor,
          title: const Text('Change Password', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dialogError != null) Text(dialogError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              TextField(
                controller: currentController,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Current Password'),
              ),
              TextField(
                controller: newController,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'New Password'),
              ),
              TextField(
                controller: confirmController,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Confirm New Password'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (newController.text != confirmController.text) {
                  setDialogState(() => dialogError = 'Passwords do not match');
                  return;
                }
                setDialogState(() => isSaving = true);
                final error = await _authService.changePassword(currentController.text, newController.text);
                if (context.mounted) {
                  if (error == null) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password updated successfully')));
                  } else {
                    setDialogState(() {
                      isSaving = false;
                      dialogError = error;
                    });
                  }
                }
              },
              child: isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('UPDATE'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final userProfile = _authService.getUserProfile();
    
    return Scaffold(
      appBar: AppBar(title: const Text('System Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildSectionHeader('Profile Information'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppTheme.cardColor, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                _buildProfileRow(Icons.person, 'Name', userProfile['name'] ?? 'Commander'),
                const Divider(color: Colors.white10),
                _buildProfileRow(Icons.email, 'Email', userProfile['email'] ?? ''),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Parent Control Mode'),
          Consumer<MonitoringProvider>(
            builder: (context, monitor, child) {
              return _buildSwitchTile(
                title: 'Monitoring Mode',
                subtitle: monitor.isMonitoringEnabled ? 'PROTECTION ACTIVE' : 'PROTECTION DISABLED',
                value: monitor.isMonitoringEnabled,
                onChanged: (val) async {
                  if (val) {
                    final proceed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: AppTheme.cardColor,
                        title: const Text('Enable Strict Monitoring?'),
                        content: const Text('In High-Security mode, ALL apps will be blocked except for those in your allowed list. System tools like Phone and Settings will remain accessible.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
                          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('ACTIVATE')),
                        ],
                      ),
                    );
                    if (proceed == true) monitor.setMonitoring(true);
                  } else {
                    monitor.setMonitoring(false);
                  }
                },
              );
            },
          ),
          Consumer<MonitoringProvider>(
            builder: (context, monitor, child) {
              return Column(
                children: [
                   _buildSwitchTile(
                    title: 'Real-time SMS Alerts',
                    subtitle: 'Send real SMS to parent when risk score is high.',
                    value: monitor.isSmsEnabled,
                    onChanged: (val) => monitor.setSmsEnabled(val),
                  ),
                  if (monitor.isSmsEnabled)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: TextField(
                        onChanged: (val) => monitor.setEmergencyContact(val),
                        controller: TextEditingController(text: monitor.emergencyContact)..selection = TextSelection.fromPosition(TextPosition(offset: monitor.emergencyContact.length)),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Emergency Contact Phone',
                          prefixIcon: Icon(Icons.contact_phone),
                          hintText: '+11234567890',
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Consumer<MonitoringProvider>(
            builder: (context, monitor, child) {
              return _buildSwitchTile(
                title: 'Dark Mode',
                subtitle: 'Toggle system interface appearance.',
                value: monitor.themeMode == ThemeMode.dark,
                onChanged: (val) => monitor.setThemeMode(val ? ThemeMode.dark : ThemeMode.light),
              );
            },
          ),
          const SizedBox(height: 24),
          const SizedBox(height: 24),
          _buildSectionHeader('Security & Transparency'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_reset, color: Colors.white54),
            title: const Text('Change Access Password', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            onTap: _showChangePasswordDialog,
            trailing: const Icon(Icons.chevron_right, color: Colors.white24),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.visibility_outlined, color: Colors.white54),
            title: const Text('Privacy & Transparency', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransparencyScreen())),
            trailing: const Icon(Icons.chevron_right, color: Colors.white24),
          ),
          const SizedBox(height: 24),
          _buildAdvancedDiagnostics(context),
          const SizedBox(height: 32),
          _buildVersionInfo(),
          const SizedBox(height: 32),
          Center(
            child: ElevatedButton.icon(
              onPressed: () async {
                await _authService.signOut();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const ParentLoginScreen()),
                    (route) => false,
                 );
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('LOGOUT & SECURE DEVICE'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: AppTheme.secondary,
                side: const BorderSide(color: AppTheme.secondary, width: 2),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildAdvancedDiagnostics(BuildContext context) {
    final logger = LoggingService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('ADVANCED SECURITY & DIAGNOSTICS', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppTheme.cardColor, borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              _buildSettinsAction(
                icon: Icons.share,
                title: 'Export Technical Logs',
                subtitle: 'Share system logs for troubleshooting',
                onTap: () async {
                  await logger.shareLogs();
                },
              ),
              const Divider(color: Colors.white10, height: 24),
              _buildSettinsAction(
                icon: Icons.delete_outline,
                title: 'Clear Local Logs',
                subtitle: 'Reset diagnostic history (Max 5MB)',
                onTap: () async {
                  final confirm = await _showConfirmDialog(context);
                  if (confirm) await logger.clearLogs();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVersionInfo() {
    return const Center(
      child: Column(
        children: [
          Text('ScrollSafe v15.0.0-PROD', style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
          Text('Final Production Hardening Active', style: TextStyle(color: Colors.white24, fontSize: 10)),
        ],
      ),
    );
  }

  Future<bool> _showConfirmDialog(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: const Text('Clear Logs?', style: TextStyle(color: Colors.white)),
        content: const Text('This will permanently delete all local diagnostic history.', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('CLEAR')),
        ],
      ),
    ) ?? false;
  }

  Widget _buildSettinsAction({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
        ],
      ),
    );
  }

  Widget _buildProfileRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
              Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Text(title, style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 14)),
    );
  }

  Widget _buildSwitchTile({required String title, required String subtitle, required bool value, required ValueChanged<bool> onChanged}) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      value: value,
      onChanged: onChanged,
      activeColor: AppTheme.primary,
      contentPadding: EdgeInsets.zero,
    );
  }
}
