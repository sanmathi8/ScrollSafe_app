import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../theme/app_theme.dart';

class ParentControlCenter extends StatefulWidget {
  const ParentControlCenter({super.key});

  @override
  _ParentControlCenterState createState() => _ParentControlCenterState();
}

class _ParentControlCenterState extends State<ParentControlCenter> {
  final _pinController = TextEditingController();

  void _showInstantUnlock(MonitoringProvider monitor) {
    if (!monitor.hasPin) {
      _showSetPinDialog(monitor);
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.transparent,
        content: _GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emergency_share, color: AppTheme.secondary, size: 48),
              const SizedBox(height: 16),
              const Text('Instant Lockdown Override', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              const Text('Enter Parent PIN to unlock all apps for 5 minutes.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 24),
              TextField(
                controller: _pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 10),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(hintText: '****', counterText: ''),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
                  ElevatedButton(
                    onPressed: () async {
                      if (_pinController.text == monitor.emergencyPin) {
                        await monitor.triggerEmergencyUnlock(5);
                        _pinController.clear();
                        Navigator.pop(context);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid PIN')));
                      }
                    },
                    child: const Text('UNLOCK'),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  void _showSetPinDialog(MonitoringProvider monitor) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.transparent,
        content: _GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Set Parent PIN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Create a 4-digit PIN for security overrides.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 16),
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'New 4-Digit PIN'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                   if (_pinController.text.length == 4) {
                     monitor.setEmergencyPin(_pinController.text);
                     _pinController.clear();
                     Navigator.pop(context);
                   }
                }, 
                child: const Text('SAVE PIN')
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monitor = Provider.of<MonitoringProvider>(context);

    // EMERGENCY COUNTDOWN
    String remaining = "--:--";
    if (monitor.isEmergencyUnlocked) {
      final diff = monitor.emergencyUnlockUntil!.difference(DateTime.now());
      remaining = "${diff.inMinutes}:${(diff.inSeconds % 60).toString().padLeft(2, '0')}";
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Parent Control Center')),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: NetworkImage('https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&q=80&w=2564&ixlib=rb-4.0.3'),
            fit: BoxFit.cover,
            opacity: 0.1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              _GlassCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Emergency Unlock', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
                        if (monitor.isEmergencyUnlocked)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                            child: Text('LIVE: $remaining', style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: monitor.isEmergencyUnlocked ? Colors.green : AppTheme.secondary,
                        child: Icon(monitor.isEmergencyUnlocked ? Icons.lock_open : Icons.lock_clock, color: Colors.white),
                      ),
                      title: const Text('Instant Lockdown Override', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: const Text('Temporarily allow all apps for 5 minutes', style: TextStyle(color: Colors.white38, fontSize: 11)),
                      trailing: monitor.isEmergencyUnlocked 
                          ? TextButton(onPressed: () => monitor.triggerEmergencyUnlock(0), child: const Text('CANCEL'))
                          : ElevatedButton(onPressed: () => _showInstantUnlock(monitor), child: const Text('UNLOCK')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    _buildToggleCard(
                      'Monitoring', 
                      'Master device protection switch', 
                      monitor.isMonitoringEnabled, 
                      Icons.security, 
                      (val) => monitor.setMonitoring(val)
                    ),
                    _buildToggleCard(
                      'Strict Mode', 
                      'Block all non-whitelisted apps', 
                      true, // Assuming V14 is Always Strict
                      Icons.shield, 
                      null // Permanent in V14
                    ),
                    _buildToggleCard(
                      'Heartbeat', 
                      'Native service link status', 
                      true, // Mock healthy link
                      Icons.favorite, 
                      null
                    ),
                    _buildToggleCard(
                      'AI Scan', 
                      'On-screen content analyzer', 
                      true, 
                      Icons.psychology, 
                      null
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToggleCard(String title, String sub, bool val, IconData icon, Function(bool)? onToggle) {
    return _GlassCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: val ? AppTheme.primary : Colors.white24, size: 32),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 4),
          Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white38, fontSize: 9)),
          const SizedBox(height: 12),
          if (onToggle != null)
             Switch(value: val, onChanged: onToggle, activeColor: AppTheme.primary)
          else 
             Container(
               padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
               decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
               child: const Text('ENABLED', style: TextStyle(color: AppTheme.primary, fontSize: 10, fontWeight: FontWeight.bold)),
             ),
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: child,
        ),
      ),
    );
  }
}
