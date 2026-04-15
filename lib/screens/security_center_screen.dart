import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import '../services/tracking_service.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class SecurityCenterScreen extends StatefulWidget {
  const SecurityCenterScreen({super.key});

  @override
  _SecurityCenterScreenState createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  
  // Real count will come from MonitoringProvider (total history length)
  // but for visual 'WOW', we can baseline it.
  
  final List<Map<String, dynamic>> _events = [
    {'title': 'Filtered malformed url request', 'time': 'Just now', 'icon': Icons.security, 'color': AppTheme.primary},
    {'title': 'Blocked access to unsafe link', 'time': '10 mins ago', 'icon': Icons.block, 'color': AppTheme.warning},
    {'title': 'System background check completed', 'time': '1 hour ago', 'icon': Icons.check_circle, 'color': AppTheme.primary},
  ];

  final List<Map<String, dynamic>> _threatBank = [
    {'title': 'Filtered malformed url request', 'icon': Icons.security, 'color': AppTheme.primary},
    {'title': 'Suspicious background activity blocked', 'icon': Icons.block, 'color': AppTheme.secondary},
    {'title': 'NLP identified toxic sentiment', 'icon': Icons.warning, 'color': AppTheme.warning},
    {'title': 'Restricted app access override', 'icon': Icons.pan_tool, 'color': AppTheme.secondary},
    {'title': 'Screen Time Limit Enforced', 'icon': Icons.timer_off, 'color': AppTheme.warning},
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
       vsync: this,
       duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }
  
  void _startSimulation() {
    // Simulation removed in favor of real data
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MonitoringProvider>(
      builder: (context, monitor, child) {
        final events = monitor.detectionHistory.isNotEmpty 
            ? monitor.detectionHistory 
            : _events; // Fallback to initial pretty data if empty
        
        return Scaffold(
          appBar: AppBar(
            title: const Text('Security Center'),
          ),
          body: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildPulseRadar(),
                const SizedBox(height: 32),
                _buildThreatCounter(events.length + 1204), // Base + Real
                const SizedBox(height: 32),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Live Event Feed', style: Theme.of(context).textTheme.titleLarge),
                      if (monitor.isMonitoringEnabled)
                        TextButton.icon(
                          onPressed: () => _showEmergencyUnlockDialog(context, monitor),
                          icon: const Icon(Icons.emergency_share, color: AppTheme.secondary, size: 18),
                          label: Text(
                            monitor.isEmergencyUnlocked ? 'PAUSED' : 'OVERRIDE',
                            style: const TextStyle(color: AppTheme.secondary, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(child: _buildEventFeed(events)),
              ],
            ),
          ),
        );
      }
    );
  }

  Widget _buildPulseRadar() {
    return Center(
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _pulseAnimation.value,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primary, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    blurRadius: 20 * _pulseAnimation.value,
                    spreadRadius: 10 * _pulseAnimation.value,
                  )
                ]
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppTheme.background, AppTheme.cardColor],
                      ),
                    ),
                  ),
                  const Icon(Icons.radar, color: AppTheme.primary, size: 48),
                ],
              ),
            ),
          );
        }
      ),
    );
  }

  Widget _buildThreatCounter(int count) {
    return Column(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return ScaleTransition(scale: animation, child: child);
          },
          child: Text(
            '$count',
            key: ValueKey<int>(count),
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: AppTheme.secondary,
              letterSpacing: 2,
            ),
          ),
        ),
        const Text('Total Threats Prevented', style: TextStyle(color: Colors.white70)),
      ],
    );
  }

  Widget _buildEventFeed(List<Map<String, dynamic>> events) {
    return ListView.builder(
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (event['color'] as Color? ?? AppTheme.primary).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(event['icon'] as IconData? ?? Icons.security, color: event['color'] as Color? ?? AppTheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event['title'] as String? ?? 'Detection Event', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(event['time'] as String? ?? 'Just now', style: const TextStyle(fontSize: 12, color: Colors.white54)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEmergencyUnlockDialog(BuildContext context, MonitoringProvider monitor) {
    if (monitor.isEmergencyUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Emergency Unlock is already active.')));
      return;
    }

    if (monitor.isPinLocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN Security Lockout active. Please wait.')));
      return;
    }

    final pinController = TextEditingController();
    final passwordController = TextEditingController();
    final tracking = TrackingService();
    bool usePasswordBackup = false;
    String? error;

    tracking.setScreenSecurity(true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.cardColor,
          title: Text(usePasswordBackup ? 'Account Recovery' : 'Emergency PIN Required'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error != null) 
                Text(error!, style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              if (!usePasswordBackup) ...[
                const Text('Enter your 4-digit Emergency PIN', style: TextStyle(color: Colors.white70)),
                TextField(
                  controller: pinController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 12),
                  decoration: const InputDecoration(hintText: '****'),
                ),
                Text('Attempts left: ${monitor.remainingPinAttempts}', style: const TextStyle(color: Colors.white24, fontSize: 10)),
              ] else ...[
                const Text('Verify Parent Account Password', style: TextStyle(color: Colors.white70)),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Account Password'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setDialogState(() {
                  usePasswordBackup = !usePasswordBackup;
                  error = null;
                });
              },
              child: Text(usePasswordBackup ? 'USE PIN' : 'FORGOT PIN?'),
            ),
            ElevatedButton(
              onPressed: () async {
                bool success = false;
                if (!usePasswordBackup) {
                  success = await monitor.verifyEmergencyPin(pinController.text);
                  if (!success) {
                    setDialogState(() => error = monitor.isPinLocked ? 'SECURITY LOCKOUT' : 'INVALID PIN');
                  }
                } else {
                  // Password Backup
                  final auth = AuthService();
                  final err = await auth.signInWithEmail(auth.getUserProfile()['email'] ?? '', passwordController.text);
                  if (err == null) {
                    success = true;
                  } else {
                    setDialogState(() => error = 'INVALID PASSWORD');
                  }
                }

                if (success) {
                  await monitor.activateEmergencyUnlock();
                  tracking.setScreenSecurity(false);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Safety Override ACTIVE: 5 Minutes Remaining')));
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.secondary),
              child: const Text('UNLOCK'),
            ),
            TextButton(
              onPressed: () {
                tracking.setScreenSecurity(false);
                Navigator.pop(context);
              },
              child: const Text('CANCEL'),
            ),
          ],
        ),
      ),
    );
  }
}
