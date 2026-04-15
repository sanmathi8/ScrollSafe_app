import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_theme.dart';
import '../services/tracking_service.dart';

class PermissionGuideScreen extends StatefulWidget {
  final VoidCallback onAllPermissionsGranted;
  const PermissionGuideScreen({super.key, required this.onAllPermissionsGranted});

  @override
  _PermissionGuideScreenState createState() => _PermissionGuideScreenState();
}

class _PermissionGuideScreenState extends State<PermissionGuideScreen> {
  final TrackingService _trackingService = TrackingService();

  bool _accessibilityGranted = false;
  bool _usageGranted = false;
  bool _smsGranted = false;
  bool _notificationGranted = false;

  @override
  void initState() {
    super.initState();
    _checkAllPermissions();
  }

  Future<void> _checkAllPermissions() async {
    final accessibility = await _trackingService.checkAccessibilityPermission();
    final usage = await _trackingService.checkUsagePermission();
    final notification = await Permission.notification.isGranted;
    final sms = await Permission.sms.isGranted;

    if (mounted) {
      setState(() {
        _accessibilityGranted = accessibility;
        _usageGranted = usage;
        _notificationGranted = notification;
        _smsGranted = sms;
      });

      if (usage && notification && sms && accessibility) {
        widget.onAllPermissionsGranted();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.background, AppTheme.cardColor],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.security, size: 64, color: AppTheme.primary),
                const SizedBox(height: 24),
                const Text(
                  'Safety Setup',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: -1),
                ),
                const SizedBox(height: 8),
                const Text(
                  'ScrollSafe needs these permissions to protect your device from unsafe content.',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 40),
                Expanded(
                  child: ListView(
                    children: [
                      _buildStep(
                        index: 1,
                        title: 'Usage Access',
                        subtitle: 'App Awareness: Allows ScrollSafe to see which app is currently active so only whitelisted apps run.',
                        isGranted: _usageGranted,
                        onTap: () => _trackingService.requestUsagePermission(),
                      ),
                      _buildStep(
                        index: 2,
                        title: 'Emergency SMS Alerts',
                        subtitle: 'Parental Notification: Sends high-priority security alerts to the configured emergency contact.',
                        isGranted: _smsGranted,
                        onTap: () async {
                          await Permission.sms.request();
                          _checkAllPermissions();
                        },
                      ),
                      _buildStep(
                        index: 3,
                        title: 'System Notifications',
                        subtitle: 'Dashboard Updates: Required to provide immediate feedback on safety status and block events.',
                        isGranted: _notificationGranted,
                        onTap: () async {
                          await Permission.notification.request();
                          _checkAllPermissions();
                        },
                      ),
                      _buildStep(
                        index: 4,
                        title: 'Accessibility Protection',
                        subtitle: 'Deep Security: Required for real-time app blocking and harmful content scanning.',
                        isGranted: _accessibilityGranted,
                        onTap: () async {
                          await _trackingService.openAccessibilitySettings();
                          // The lifecycle observer in OnboardingGuard will trigger a re-check when returning
                        },
                      ),
                      const SizedBox(height: 32),
                      // PROMINENT TROUBLESHOOTING
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.orangeAccent.withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.help_outline, color: Colors.orangeAccent),
                                SizedBox(width: 12),
                                Text(
                                  "Can't find ScrollSafe?",
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              "Accessibility menus vary by phone brand. Tap below for step-by-step guidance.",
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: () => _showTroubleshootDialog(context),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.orangeAccent),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('SHOW HELP FOR MY PHONE', style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: (_usageGranted && _smsGranted && _notificationGranted && _accessibilityGranted) 
                        ? widget.onAllPermissionsGranted 
                        : _checkAllPermissions,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (_usageGranted && _smsGranted && _notificationGranted && _accessibilityGranted)
                          ? AppTheme.primary
                          : Colors.grey.withOpacity(0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(
                      (_usageGranted && _smsGranted && _notificationGranted && _accessibilityGranted)
                          ? 'CONTINUE TO DASHBOARD'
                          : 'CHECK STATUS', 
                      style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep({required int index, required String title, required String subtitle, required bool isGranted, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: InkWell(
        onTap: isGranted ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isGranted ? AppTheme.primary.withValues(alpha: 0.5) : Colors.white10),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isGranted ? AppTheme.primary : AppTheme.cardColor,
                ),
                child: Center(
                  child: isGranted
                      ? const Icon(Icons.check, color: Colors.black)
                      : Text('$index', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(title, style: TextStyle(color: isGranted ? AppTheme.primary : Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isGranted ? AppTheme.primary.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isGranted ? 'LIVE' : 'INACTIVE',
                            style: TextStyle(
                              color: isGranted ? AppTheme.primary : Colors.red,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                ),
              ),
              if (!isGranted)
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: const Icon(Icons.arrow_forward_ios, size: 14, color: AppTheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTroubleshootDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Find Accessibility Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Accessibility settings vary by phone manufacturer. Select your brand:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 16),
                  _buildBrandChip('Samsung', context, setDialogState),
                  _buildBrandChip('Xiaomi / Redmi', context, setDialogState),
                  _buildBrandChip('Vivo / iQOO', context, setDialogState),
                  _buildBrandChip('Oppo / Realme', context, setDialogState),
                  _buildBrandChip('Other Android 13+', context, setDialogState),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 12),
                  if (_selectedBrand == null)
                    const Text('Select a brand above to see instructions.', style: TextStyle(color: Colors.white38, fontSize: 12, fontStyle: FontStyle.italic))
                  else
                    _buildBrandInstructions(_selectedBrand!),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('GOT IT')),
            ],
          );
        }
      ),
    );
  }

  String? _selectedBrand;

  Widget _buildBrandChip(String label, BuildContext context, StateSetter setDialogState) {
    final isSelected = _selectedBrand == label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: InkWell(
        onTap: () {
          setDialogState(() {
            _selectedBrand = label;
          });
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primary.withOpacity(0.2) : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isSelected ? AppTheme.primary : Colors.white10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(color: isSelected ? AppTheme.primary : Colors.white, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
              if (isSelected) const Icon(Icons.check_circle, color: AppTheme.primary, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandInstructions(String brand) {
    List<String> steps = [];
    String note = "";

    if (brand.contains('Samsung')) {
      steps = [
        'Open Settings -> Accessibility',
        'Tap on "Installed Apps"',
        'Find "ScrollSafe" and toggle it ON'
      ];
    } else if (brand.contains('Xiaomi')) {
      steps = [
        'Open Settings -> Additional Settings',
        'Tap on Accessibility -> Downloaded Apps',
        'Find "ScrollSafe" and enable it'
      ];
      note = 'MIUI: Enable "Autostart" in App Info for best results.';
    } else if (brand.contains('Vivo')) {
      steps = [
        'Open Settings -> Accessibility',
        'Tap on "More settings" -> "Installed services"',
        'Find "ScrollSafe" and enable the toggle'
      ];
    } else if (brand.contains('Oppo')) {
      steps = [
        'Open Settings -> Accessibility',
        'Tap on "Installed services"',
        'Select ScrollSafe and turn it ON'
      ];
    } else {
      steps = [
        'Open Settings -> Accessibility',
        'Look for "Downloaded Apps" or "Installed Services"',
        'Select ScrollSafe and enable the toggle'
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...steps.map((s) => Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('• ', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold)),
              Expanded(child: Text(s, style: const TextStyle(color: Colors.white70, fontSize: 13))),
            ],
          ),
        )),
        const SizedBox(height: 12),
        const Text('Android 13+ Restricted Setting?', style: TextStyle(color: AppTheme.secondary, fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 4),
        const Text('If setting is greyed out: App Info -> 3 dots (top right) -> Allow restricted settings.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(note, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontStyle: FontStyle.italic)),
        ]
      ],
    );
  }
}
