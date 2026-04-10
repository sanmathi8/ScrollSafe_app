import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import '../theme/app_theme.dart';

class SecurityCenterScreen extends StatefulWidget {
  const SecurityCenterScreen({Key? key}) : super(key: key);

  @override
  _SecurityCenterScreenState createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _threatTimer;
  
  int _threatCount = 1204;
  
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
    
    _startSimulation();
  }
  
  void _startSimulation() {
     _threatTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
        if (!mounted) return;
        final rand = Random();
        
        // Randomly decide if a threat occurred this tick
        if (rand.nextInt(10) > 4) {
           setState(() {
             _threatCount++;
             
             final newEvent = _threatBank[rand.nextInt(_threatBank.length)];
             _events.insert(0, {
                'title': newEvent['title'],
                'time': 'Just now',
                'icon': newEvent['icon'],
                'color': newEvent['color'],
             });
             
             if (_events.length > 8) _events.removeLast();
             
             for (int i = 1; i < _events.length; i++) {
                _events[i]['time'] = '${i * 3} mins ago';
             }
           });
        }
     });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _threatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            _buildThreatCounter(),
            const SizedBox(height: 32),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Live Event Feed', style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: 16),
            Expanded(child: _buildEventFeed()),
          ],
        ),
      ),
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
                      color: AppTheme.primary.withValues(alpha: 0.3),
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

  Widget _buildThreatCounter() {
    return Column(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return ScaleTransition(scale: animation, child: child);
          },
          child: Text(
            '$_threatCount',
            key: ValueKey<int>(_threatCount),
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

  Widget _buildEventFeed() {
    return ListView.builder(
      itemCount: _events.length,
      itemBuilder: (context, index) {
        final event = _events[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (event['color'] as Color).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(event['icon'] as IconData, color: event['color'] as Color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(event['time'] as String, style: const TextStyle(fontSize: 12, color: Colors.white54)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
