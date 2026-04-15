import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/tracking_service.dart';
import '../services/device_service.dart';
import 'dart:async';
import 'dart:io';
import 'package:google_fonts/google_fonts.dart';

class RepairConnectionScreen extends StatefulWidget {
  const RepairConnectionScreen({Key? key}) : super(key: key);

  @override
  State<RepairConnectionScreen> createState() => _RepairConnectionScreenState();
}

class _RepairConnectionScreenState extends State<RepairConnectionScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  final TrackingService _trackingService = TrackingService();
  DeviceBrand _brand = DeviceBrand.generic;
  int _sdkInt = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
    _initDeviceDetails();
  }

  Future<void> _initDeviceDetails() async {
    final brand = await DeviceService.getBrand();
    final sdk = await DeviceService.getAndroidVersion();
    if (mounted) {
      setState(() {
        _brand = brand;
        _sdkInt = sdk;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showPinVerifyDialog() {
    final TextEditingController pinController = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Parent Authorization', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter Parental PIN to temporarily bypass protection.', 
              style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 20),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 10),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '****',
                hintStyle: TextStyle(color: Colors.white24),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final monitor = Provider.of<MonitoringProvider>(context, listen: false);
              final success = await monitor.verifyEmergencyPin(pinController.text);
              if (success) {
                monitor.setBypass(true);
                if (mounted) Navigator.pop(context);
              } else {
                if (mounted) {
                   ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invalid PIN. Access Denied.')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('VERIFY', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.warning_amber_rounded, size: 80, color: Colors.redAccent),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Setup Required',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Enable Accessibility to activate real-time protection and app blocking.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildDisclosureCard(),
                  const SizedBox(height: 32),
                  Consumer<MonitoringProvider>(
                    builder: (context, monitor, _) {
                      String message = '';
                      switch (monitor.health) {
                        case AccessibilityHealth.globalDisabled:
                          message = 'System Accessibility is OFF.';
                          break;
                        case AccessibilityHealth.serviceDisabled:
                          message = 'ScrollSafe Service is OFF.';
                          break;
                        case AccessibilityHealth.notFound:
                          message = 'Service not found in system.';
                          break;
                        default:
                          message = 'Accessibility connection lost.';
                      }
                      return Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 48),
                  _buildActionButton(
                    label: 'OPEN SETTINGS',
                    icon: Icons.settings_accessibility_rounded,
                    color: Colors.blueAccent,
                    onTap: () => _trackingService.openAccessibilitySettings(),
                  ),
                  const SizedBox(height: 16),
                  _buildActionButton(
                    label: 'RETRY CONNECTION',
                    icon: Icons.refresh_rounded,
                    color: Colors.white.withValues(alpha: 0.1),
                    textColor: Colors.white,
                    onTap: () {
                      Provider.of<MonitoringProvider>(context, listen: false).refreshStatus();
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildActionButton(
                    label: 'EMERGENCY CONTACT',
                    icon: Icons.phone_callback_rounded,
                    color: Colors.greenAccent.withValues(alpha: 0.1),
                    textColor: Colors.greenAccent,
                    onTap: () {
                      final contact = Provider.of<MonitoringProvider>(context, listen: false).emergencyContact;
                      // Opens dialer intent
                      _trackingService.goToHome(); // Temporary fallback or implementation
                    },
                  ),
                  if (!_isLoading && DeviceService.hasBrandGuidance(_sdkInt, _brand))
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: _buildActionButton(
                        label: 'SERVICE NOT SHOWING?',
                        icon: Icons.help_outline_rounded,
                        color: Colors.orangeAccent.withValues(alpha: 0.1),
                        textColor: Colors.orangeAccent,
                        onTap: _showTroubleshootingGuide,
                      ),
                    ),
                  const SizedBox(height: 32),
                  GestureDetector(
                    onTap: _showPinVerifyDialog,
                    child: Text(
                      'Continue without protection (Not recommended)',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.3),
                        fontSize: 13,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDisclosureCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: Colors.blueAccent),
              const SizedBox(width: 8),
              const Text(
                'PROMINENT DISCLOSURE',
                style: TextStyle(
                  color: Colors.blueAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'ScrollSafe uses the Accessibility Service API to provide high-level parental protection:',
            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildDisclosurePoint(Icons.visibility_rounded, 'Identify and block harmful screen content in real-time.'),
          _buildDisclosurePoint(Icons.app_blocking_rounded, 'Detect foreground apps to enforce parental limits.'),
          _buildDisclosurePoint(Icons.security_rounded, 'Prevent unauthorized disabling of safety features.'),
          const SizedBox(height: 12),
          const Text(
            'This data is processed locally and used strictly for protection. No data is shared with third parties without parental consent.',
            style: TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclosurePoint(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: Colors.white38),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    Color textColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  void _showTroubleshootingGuide() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Color(0xFF151515),
          borderRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Troubleshooting Guide',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => Navigator.pop(context),
                )
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_brand == DeviceBrand.vivo || _sdkInt >= 33) ...[
                      _buildGuideStep(
                        title: '1. Allow Restricted Settings',
                        description: 'Android 13+ blocks accessibility for sideloaded apps by default.',
                        steps: [
                          'Go to phone Settings > Apps.',
                          'Find "ScrollSafe" in the list.',
                          'Tap the 3 vertical dots (top right).',
                          'Tap "Allow restricted settings".',
                          'Enter your PIN/Fingerprint.'
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_brand == DeviceBrand.samsung) ...[
                      _buildGuideStep(
                        title: '2. Disable Auto Blocker',
                        description: 'Samsung security may block ADB-installed accessibility services.',
                        steps: [
                          'Open Settings > Security and Privacy.',
                          'Find "Auto Blocker".',
                          'Turn it OFF temporarily to enable the service.',
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_brand == DeviceBrand.xiaomi) ...[
                      _buildGuideStep(
                        title: 'Redmi/Xiaomi: Background Performance',
                        description: 'HyperOS/MIUI requires secondary permissions for monitoring.',
                        steps: [
                          'Settings > Apps > Manage Apps > ScrollSafe.',
                          'Enable "Autostart".',
                          'Other Permissions > Enable "Display pop-up windows while running in background".',
                          'Battery Saver > Select "No restrictions".'
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_brand == DeviceBrand.oppo) ...[
                      _buildGuideStep(
                        title: 'Realme/Oppo: Power Management',
                        description: 'ColorOS/Realme UI requires background activity permission.',
                        steps: [
                          'Settings > Apps > App Management > ScrollSafe.',
                          'Tap the 3 vertical dots (top right) > "Allow restricted settings".',
                          'Battery usage > Enable "Allow background activity".',
                          'Ensure "Pause app activity if unused" is DISABLED.'
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_brand == DeviceBrand.huawei) ...[
                      _buildGuideStep(
                        title: 'Huawei: App Launch Management',
                        description: 'Prevent the app from being closed by power management.',
                        steps: [
                          'Settings > Battery > App Launch.',
                          'Find ScrollSafe and toggle off "Manage automatically".',
                          'Ensure "Auto-launch" and "Run in background" are enabled.',
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                    _buildGuideStep(
                      title: 'Optimization: Battery',
                      description: 'Prevent the background service from being killed.',
                      steps: [
                        'Long press ScrollSafe icon > App Info.',
                        'Battery > Select "Unrestricted" (or "No protections").',
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildGuideStep(
                      title: 'For Developers: Xiaomi/MIUI Fix',
                      description: 'Common fix for Redmi/Xiaomi devices if Installation Fails:',
                      steps: [
                        'Go to Settings > About Phone > Tap "MIUI Version" 7 times.',
                        'Go to Settings > Additional Settings > Developer Options.',
                        'Enable "USB Debugging" and "Install via USB".',
                        'Also enable "USB Debugging (Security Settings)".',
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildGuideStep(
                      title: 'For Developers: ADB Fix',
                      description: 'If you see "Device Unauthorized" on your PC:',
                      steps: [
                        'Unplug and replug the USB cable.',
                        'Check phone for "Allow USB debugging" prompt.',
                        'Check "Always allow from this computer".',
                        'Restart PC ADB server if prompt doesn\'t appear.',
                      ],
                    ),
                    const SizedBox(height: 40),
                    Center(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          minimumSize: const Size(200, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('GOT IT', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideStep({required String title, required String description, required List<String> steps}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(description, style: const TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: steps.map((step) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_outline, size: 16, color: Colors.blueAccent),
                  const SizedBox(width: 12),
                  Expanded(child: Text(step, style: const TextStyle(color: Colors.white70, fontSize: 14))),
                ],
              ),
            )).toList(),
          ),
        ),
      ],
    );
  }
}
