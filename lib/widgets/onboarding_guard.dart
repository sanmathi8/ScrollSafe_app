import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../services/monitoring_provider.dart';
import '../services/tracking_service.dart';
import '../screens/permission_guide_screen.dart';
import '../screens/app_selector_screen.dart';
import '../screens/setup_pin_screen.dart';

class OnboardingGuard extends StatefulWidget {
  final Widget child;
  const OnboardingGuard({Key? key, required this.child}) : super(key: key);

  @override
  _OnboardingGuardState createState() => _OnboardingGuardState();
}

class _OnboardingGuardState extends State<OnboardingGuard> with WidgetsBindingObserver {
  bool _allPermissionsGranted = false;
  bool _isChecking = true;
  final TrackingService _trackingService = TrackingService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  Future<void> _checkPermissions() async {
    final monitor = Provider.of<MonitoringProvider>(context, listen: false);
    final accessibility = await _trackingService.checkAccessibilityPermission();
    final usage = await _trackingService.checkUsagePermission();
    final notification = await Permission.notification.isGranted;
    final sms = await Permission.sms.isGranted;

    if (mounted) {
      setState(() {
        _allPermissionsGranted = usage && notification && sms && accessibility;
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_allPermissionsGranted) {
      return PermissionGuideScreen(
        onAllPermissionsGranted: () {
          setState(() {
            _allPermissionsGranted = true;
          });
        },
      );
    }

    final monitor = Provider.of<MonitoringProvider>(context);
    
    if (!monitor.hasPin) {
      // FORCE PIN SETUP
      return const SetupPinScreen();
    }

    if (!monitor.isSetupComplete) {
      // FORCE APP SELECTION
      return const AppSelectorScreen();
    }

    return widget.child;
  }
}
