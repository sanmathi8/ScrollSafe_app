import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';
import 'app_selector_screen.dart';
import '../services/tracking_service.dart';
import '../services/monitoring_provider.dart';
import 'analytics_dashboard.dart';
import 'parent_control_center.dart';
import 'limit_settings_screen.dart';

class CommanderDashboard extends StatefulWidget {
  const CommanderDashboard({super.key});

  @override
  _CommanderDashboardState createState() => _CommanderDashboardState();
}

class _CommanderDashboardState extends State<CommanderDashboard> {
  final TrackingService _trackingService = TrackingService();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    bool usageGranted = await _trackingService.checkUsagePermission();
    if (!usageGranted) await _trackingService.requestUsagePermission();
    
    bool accessibilityGranted = await _trackingService.checkAccessibilityPermission();
    if (!accessibilityGranted) {
      if (mounted) {
        _showPermissionDialog();
      }
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
             Icon(Icons.security, color: AppTheme.secondary),
             SizedBox(width: 12),
             Text('Security Alert', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Text(
          'To enable real-time detection and blocking, please enable ScrollSafe in Accessibility settings.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              _trackingService.openAccessibilitySettings();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('OPEN SETTINGS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAppDetails(String pkg, String name) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => AppDetailsBottomSheet(pkg: pkg, name: name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Commander Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.apps),
            tooltip: 'App Control',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AppSelectorScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          )
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusBanners(monitor),
                  if (monitor.isMonitoringEnabled || !monitor.isSimPresent || !monitor.isOnline || !monitor.isAccessibilityEnabled)
                    const SizedBox(height: 16),
                  
                  // NEW PERSISTENT THREAT COUNTER (V11)
                  _buildThreatCounter(monitor),
                  const SizedBox(height: 24),
                  
                  _buildParentalToggle(monitor),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFeatureButton(
                          context, 
                          'Analytics', 
                          'Behavior trends', 
                          Icons.insights_rounded,
                          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsDashboard())),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildFeatureButton(
                          context, 
                          'Command', 
                          'Overrides', 
                          Icons.settings_suggest_rounded,
                          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentControlCenter())),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  _buildFeatureButton(
                    context, 
                    'App Usage Limits', 
                    'Set daily time budgets per app', 
                    Icons.hourglass_bottom_rounded,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LimitSettingsScreen())),
                  ),
                  const SizedBox(height: 24),
                  _buildRiskGauge(monitor),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Live Feed', style: Theme.of(context).textTheme.titleLarge),
                      if (monitor.currentTopApp != null)
                         Container(
                           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                           decoration: BoxDecoration(color: AppTheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                           child: const Text('TRACKING ACTIVE', style: TextStyle(color: AppTheme.primary, fontSize: 10, fontWeight: FontWeight.bold)),
                         ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const SizedBox(height: 16),
                  _buildEmergencySOS(context, monitor),
                  const SizedBox(height: 16),
                  _buildAppList(monitor),
                  const SizedBox(height: 24),
                  _buildSafetyDisclaimer(),
                ],
              ),
            ),
          ),
          
          // V17: Synchronizing Overlay
          if (monitor.isSynchronizing)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.85),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppTheme.primary),
                      const SizedBox(height: 24),
                      Text(
                        'SYSTEM SYNCHRONIZING',
                        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Hardening native security layers...',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmergencySOS(BuildContext context, MonitoringProvider monitor) {
    final bool isOnCooldown = monitor.isSosOnCooldown;
    
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isOnCooldown ? Colors.white.withOpacity(0.05) : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isOnCooldown ? Colors.white10 : Colors.redAccent.withOpacity(0.3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isOnCooldown ? null : () => _confirmEmergency(context, monitor),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isOnCooldown ? Colors.white10 : Colors.redAccent, 
                    shape: BoxShape.circle
                  ),
                  child: Icon(
                    isOnCooldown ? Icons.timer_outlined : Icons.flash_on, 
                    color: isOnCooldown ? Colors.white38 : Colors.white, 
                    size: 24
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isOnCooldown ? 'SOS COOLDOWN' : 'EMERGENCY SOS', 
                        style: TextStyle(
                          color: isOnCooldown ? Colors.white38 : Colors.redAccent, 
                          fontWeight: FontWeight.bold, 
                          fontSize: 16, 
                          letterSpacing: 1
                        )
                      ),
                      Text(
                        isOnCooldown 
                          ? 'Available again in ${monitor.sosRemainingCooldown} minutes' 
                          : 'Press to immediately alert parent', 
                        style: const TextStyle(color: Colors.white70, fontSize: 12)
                      ),
                    ],
                  ),
                ),
                Icon(
                  isOnCooldown ? Icons.lock_clock : Icons.emergency_share, 
                  color: isOnCooldown ? Colors.white24 : Colors.redAccent
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmEmergency(BuildContext context, MonitoringProvider monitor) {
    if (monitor.emergencyContact.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set an emergency contact in Settings first.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: const Text('Confirm SOS Alert?', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
        content: Text('This will send a priority SMS and alert to ${monitor.emergencyContact}. Proceed?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
               Navigator.pop(context);
               await monitor.triggerEmergencyUnlock(5); // Unlock for 5 mins as part of emergency
               _trackingService.sendRealSms(monitor.emergencyContact, "🚨 SCROLLSAFE EMERGENCY: The device user has triggered an SOS alert. Immediate attention required.");
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(backgroundColor: Colors.redAccent, content: Text('SOS Alert Sent Successfully!')),
               );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('SEND ALERT', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: const Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.white38, size: 16),
              SizedBox(width: 8),
              Text('Safety Disclaimer', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'Content monitoring currently detects harmful text-based content only. Video/audio content may not be fully analyzed. Always ensure parental guidance.',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanners(MonitoringProvider monitor) {
    return Column(
      children: [
        if (!monitor.isSimPresent)
          _buildWarningBanner(
            icon: Icons.sim_card_alert,
            message: 'NO SIM CARD DETECTED',
            subMessage: 'SMS alerts will not be sent to parent.',
            color: AppTheme.secondary,
          ),
        if (!monitor.isBatteryOptimizationDisabled)
          _buildWarningBanner(
            icon: Icons.battery_saver,
            message: 'BATTERY OPTIMIZATION ACTIVE',
            subMessage: 'Service may be killed by system. Please disable.',
            color: Colors.orangeAccent,
            actionLabel: 'FIX',
            onPressed: () => monitor.requestBatteryOptimization(),
          ),
        if (!monitor.isOverlayPermissionEnabled)
          _buildWarningBanner(
            icon: Icons.layers_clear,
            message: 'OVERLAY PERMISSION MISSING',
            subMessage: 'Secondary UI guards are currently inactive.',
            color: Colors.purpleAccent,
            actionLabel: 'GRANT',
            onPressed: () => monitor.requestOverlayPermission(),
          ),
        if (!monitor.isAccessibilityEnabled)
          _buildWarningBanner(
            icon: Icons.gpp_bad,
            message: 'ACCESSIBILITY DISABLED',
            subMessage: 'AI scanning and blocking are currently inactive.',
            color: Colors.redAccent,
            actionLabel: 'FIX',
            onPressed: () => monitor.openAccessibilitySettings(),
          ),
      ],
    );
  }

  Widget _buildThreatCounter(MonitoringProvider monitor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.secondary, AppTheme.secondary.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: AppTheme.secondary.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_rounded, color: Colors.white, size: 40),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${monitor.totalThreatsPrevented}',
                  style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const Text(
                  'TOTAL THREATS PREVENTED',
                  style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                ),
              ],
            ),
          ),
          const Icon(Icons.trending_up, color: Colors.white30),
        ],
      ),
    );
  }

  Widget _buildWarningBanner({
    required IconData icon, 
    required String message, 
    required String subMessage, 
    required Color color,
    String? actionLabel,
    VoidCallback? onPressed,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1)),
                Text(subMessage, style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
          if (actionLabel != null && onPressed != null)
            TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                backgroundColor: color.withValues(alpha: 0.2),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                actionLabel,
                style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildParentalToggle(MonitoringProvider monitor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: monitor.isMonitoringEnabled ? AppTheme.primary.withValues(alpha: 0.5) : Colors.white10),
      ),
      child: Row(
        children: [
          Icon(
            monitor.isMonitoringEnabled ? Icons.shield : Icons.shield_outlined,
            color: monitor.isMonitoringEnabled ? AppTheme.primary : Colors.white38,
            size: 32,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Parental Monitoring', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  monitor.isMonitoringEnabled ? 'PROTECTION ACTIVE' : 'SYSTEM STANDBY',
                  style: TextStyle(
                    color: monitor.isMonitoringEnabled ? AppTheme.primary : Colors.white38,
                    fontSize: 12,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: monitor.isMonitoringEnabled,
            activeColor: AppTheme.primary,
            onChanged: (val) => monitor.setMonitoring(val),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureButton(BuildContext context, String title, String subtitle, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: AppTheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                   Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white24),
          ],
        ),
      ),
    );
  }

  Widget _buildRiskGauge(MonitoringProvider monitor) {
    Color riskColor = monitor.currentRiskLabel == "HIGH" 
        ? AppTheme.secondary 
        : (monitor.currentRiskLabel == "MEDIUM" ? AppTheme.warning : AppTheme.primary);
        
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.cardColor,
              boxShadow: [
                BoxShadow(
                  color: riskColor.withValues(alpha: 0.2),
                  blurRadius: 40,
                  spreadRadius: 10,
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${monitor.currentRiskScore.toInt()}',
                style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: riskColor),
              ),
              const Text('GLOBAL RISK SCORE', style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 2)),
              const SizedBox(height: 8),
              Text(
                monitor.currentRiskLabel,
                style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAppList(MonitoringProvider monitor) {
    final recentPackages = monitor.recentAppPackages;
    final topApp = monitor.currentTopApp;

    if (recentPackages.isEmpty && topApp == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.only(top: 40),
          child: Text('No recent activity recorded today', style: TextStyle(color: Colors.white24)),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: recentPackages.length,
      itemBuilder: (context, index) {
        final pkg = recentPackages[index];
        final name = monitor.getAppDisplayName(pkg);
        final iconBase64 = monitor.getAppIconBase64(pkg);
        
        final isLive = pkg == topApp;
        final riskLabel = monitor.getAppRiskLabel(pkg);
        final todayTotal = monitor.getTodayUsage(pkg);
        final lastUsed = monitor.getLastUsed(pkg);
        
        Color riskColor = riskLabel == "HIGH" ? AppTheme.secondary : (riskLabel == "MEDIUM" ? AppTheme.warning : AppTheme.primary);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            onTap: () => _showAppDetails(pkg, name),
            leading: Stack(
              children: [
                CircleAvatar(
                  backgroundColor: isLive ? AppTheme.primary.withOpacity(0.1) : Colors.white10,
                  backgroundImage: (iconBase64 != null && iconBase64.isNotEmpty) 
                      ? MemoryImage(base64Decode(iconBase64)) 
                      : null,
                  child: (iconBase64 == null || iconBase64.isEmpty) 
                      ? Icon(Icons.android, color: isLive ? AppTheme.primary : Colors.white54)
                      : null,
                ),
                if (isLive)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.cardColor, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            title: Row(
              children: [
                Expanded(child: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                if (isLive)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                    child: const Text('LIVE', style: TextStyle(color: AppTheme.primary, fontSize: 8, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Today: ${_formatDurationLong(todayTotal)}${isLive ? " (+Live)" : ""}',
                  style: TextStyle(color: isLive ? AppTheme.primary : Colors.white38, fontSize: 11),
                ),
                if (!isLive && lastUsed != null)
                  Text(
                    'Last used: ${_formatTime(lastUsed)}',
                    style: const TextStyle(color: Colors.white24, fontSize: 10),
                  ),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(riskLabel, style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 10)),
                const Icon(Icons.chevron_right, color: Colors.white10, size: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDurationLong(Duration d) {
    if (d.inHours > 0) {
      return "${d.inHours}h ${d.inMinutes.remainder(60)}m";
    }
    if (d.inMinutes > 0) {
      return "${d.inMinutes}m ${d.inSeconds.remainder(60)}s";
    }
    return "${d.inSeconds}s";
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return 'Earlier today';
  }

  String _getFriendlyName(String pkg) {
    if (pkg.contains('chrome')) return 'Chrome Browser';
    if (pkg.contains('youtube')) return 'YouTube';
    if (pkg.contains('instagram')) return 'Instagram';
    if (pkg.contains('facebook')) return 'Facebook';
    if (pkg.contains('whatsapp')) return 'WhatsApp';
    return pkg.split('.').last.toUpperCase();
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    return "${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}";
  }
}

class AppDetailsBottomSheet extends StatelessWidget {
  final String pkg;
  final String name;

  const AppDetailsBottomSheet({super.key, required this.pkg, required this.name});

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);
    final isLive = monitor.currentTopApp == pkg;
    final todayUsage = monitor.getTodayUsage(pkg);
    final sessionUsage = isLive ? monitor.getCurrentSessionDuration() : Duration.zero;
    final riskLabel = monitor.getAppRiskLabel(pkg);
    final reasons = monitor.getAppRiskReasons(pkg);
    
    final iconBase64 = monitor.getAppIconBase64(pkg);
    
    Color riskColor = riskLabel == "HIGH" ? AppTheme.secondary : (riskLabel == "MEDIUM" ? AppTheme.warning : AppTheme.primary);

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1), 
                  borderRadius: BorderRadius.circular(16),
                  image: (iconBase64 != null && iconBase64.isNotEmpty)
                      ? DecorationImage(image: MemoryImage(base64Decode(iconBase64)), fit: BoxFit.cover)
                      : null,
                ),
                child: (iconBase64 == null || iconBase64.isEmpty)
                    ? const Icon(Icons.android, color: AppTheme.primary, size: 32)
                    : const SizedBox(width: 32, height: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    Text(pkg, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Text(riskLabel, style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 32),
          const Text('USAGE METRICS', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildMetricCard('Today', _formatDuration(todayUsage), Icons.calendar_today),
              const SizedBox(width: 12),
              _buildMetricCard('Session', _formatDuration(sessionUsage), Icons.timer_outlined),
            ],
          ),
          const SizedBox(height: 24),
          if (reasons.isNotEmpty) ...[
            const Text('RISK FACTORS', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 12),
            ...reasons.map((r) => Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: AppTheme.warning, size: 16),
                  const SizedBox(width: 8),
                  Text(r, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            )).toList(),
          ] else
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No security risks detected for this app.', style: TextStyle(color: Colors.white24, fontSize: 12)),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white10),
              child: const Text('CLOSE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.primary, size: 20),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    if (d.inHours > 0) return "${d.inHours}h ${twoDigits(d.inMinutes.remainder(60))}m";
    return "${twoDigits(d.inMinutes.remainder(60))}m ${twoDigits(d.inSeconds.remainder(60))}s";
  }
}
