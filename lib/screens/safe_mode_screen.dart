import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/auth_service.dart';
import 'parent_login_screen.dart';

class SafeModeScreen extends StatefulWidget {
  const SafeModeScreen({Key? key}) : super(key: key);

  @override
  State<SafeModeScreen> createState() => _SafeModeScreenState();
}

class _SafeModeScreenState extends State<SafeModeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initial refresh
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MonitoringProvider>().refreshStatus();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<MonitoringProvider>().refreshStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Deep slate
      body: SafeArea(
        child: Consumer<MonitoringProvider>(
          builder: (context, monitor, child) {
            return Column(
              children: [
                const SizedBox(height: 24),
                // Header section
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.gpp_bad_rounded,
                    color: Colors.redAccent,
                    size: 64,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'PROTECTION DISABLED',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Critical protection services have been interrupted. Access to parent dashboard is locked for security.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // Permissions List
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    children: [
                      _buildPermissionCard(
                        context,
                        title: 'Accessibility Service',
                        subtitle: 'Required for real-time app blocking',
                        isHealthy: monitor.isAccessibilityEnabled,
                        onFix: () => monitor.openAccessibilitySettings(),
                      ),
                      _buildPermissionCard(
                        context,
                        title: 'Usage Access',
                        subtitle: 'Needed to track active apps',
                        isHealthy: monitor.isUsageAccessEnabled,
                        onFix: () => monitor.requestUsageAccess(),
                      ),
                      _buildPermissionCard(
                        context,
                        title: 'Display Over Other Apps',
                        subtitle: 'Required to show block screens',
                        isHealthy: monitor.isOverlayPermissionEnabled,
                        onFix: () => monitor.requestOverlayPermission(),
                      ),
                      _buildPermissionCard(
                        context,
                        title: 'Battery Optimization',
                        subtitle: 'Prevents system from killing ScrollSafe',
                        isHealthy: monitor.isBatteryOptimizationDisabled,
                        onFix: () => monitor.requestBatteryOptimization(),
                      ),
                      _buildPermissionCard(
                        context,
                        title: 'Emergency SMS Alerts',
                        subtitle: 'Required for parental notifications',
                        isHealthy: monitor.isSmsPermissionGranted,
                        onFix: () => monitor.requestSmsPermission(),
                      ),
                      _buildPermissionCard(
                        context,
                        title: 'System Notifications',
                        subtitle: 'Required for safety status updates',
                        isHealthy: monitor.isNotificationPermissionEnabled,
                        onFix: () => monitor.requestNotificationPermission(),
                      ),
                    ],
                  ),
                ),

                // Footer Actions
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => monitor.refreshStatus(),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: Colors.blueAccent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('RE-VERIFY SYSTEM HEALTH'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor: const Color(0xFF1E293B),
                              title: const Text('Confirm Logout', style: TextStyle(color: Colors.white)),
                              content: const Text('Access to the dashboard is currently restricted. Logging out will end the current session.', style: TextStyle(color: Colors.white70)),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Logout', style: TextStyle(color: Colors.redAccent)),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true && mounted) {
                            await context.read<MonitoringProvider>().logout();
                            await AuthService().signOut();
                            // addPostFrameCallback prevents !_debugLocked assertion
                            // when navigating from within the builder overlay stack
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (_) => const ParentLoginScreen()),
                                (route) => false,
                              );
                            });
                          }
                        },
                        child: const Text(
                          'Logout of Parent Account',
                          style: TextStyle(color: Colors.white38),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPermissionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool isHealthy,
    required VoidCallback onFix,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHealthy ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isHealthy ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isHealthy ? Icons.check_circle_rounded : Icons.warning_rounded,
              color: isHealthy ? Colors.greenAccent : Colors.orangeAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  isHealthy ? 'ACTIVE' : 'INACTIVE',
                  style: TextStyle(
                    color: isHealthy ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          if (!isHealthy)
            ElevatedButton(
              onPressed: onFix,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.1),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('FIX', style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
