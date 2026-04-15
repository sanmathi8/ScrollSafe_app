import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'screens/parent_login_screen.dart';
import 'screens/home_layout.dart';
import 'services/monitoring_provider.dart';
import 'services/auth_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'services/tracking_service.dart';
import 'services/logging_service.dart';
import 'widgets/block_overlay.dart';
import 'widgets/onboarding_guard.dart';
import 'package:scrollsafe_app/screens/repair_connection_screen.dart'; // V15
import 'screens/safe_mode_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  
  // V16: Global Error Hardening
  FlutterError.onError = (errorDetails) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };
  
  // Catch async errors
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MonitoringProvider(), lazy: true),
      ],
      child: const ScrollSafeApp(),
    ),
  );
}

class ScrollSafeApp extends StatelessWidget {
  const ScrollSafeApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<MonitoringProvider>(
      builder: (context, monitor, child) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          title: 'ScrollSafe',
          debugShowCheckedModeBanner: false,
          themeMode: monitor.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          builder: (context, child) {
            // IMPORTANT: Do NOT use a nested Navigator here — it causes
            // the !_debugLocked assertion when both navigators push/pop
            // simultaneously during transitions.
            return Stack(
              children: [
                child ?? const SizedBox.shrink(),
                if (monitor.needsRepair)
                  const Positioned.fill(
                    child: SafeModeScreen(),
                  ),
              ],
            );
          },
          home: const SplashScreen(),
        );
      },
    );
  }
}

/// Lightweight splash that resolves auth state without blocking the UI thread.
class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String _initStatus = 'Warming up engines...';
  String _errorDetails = '';
  Timer? _failsafeTimer;

  @override
  void initState() {
    super.initState();
    _startFailsafeTimer();
    _startInitializationSequence();
  }

  void _startFailsafeTimer() {
    // If we haven't reached the next screen in 20 seconds, force a move to Login
    _failsafeTimer = Timer(const Duration(seconds: 20), () {
      if (mounted) {
        _log('[INIT] FAILSAFE TRIGGERED: Startup took too long.');
        _navigateToNextScreen(isFailsafe: true);
      }
    });
  }

  void _navigateToNextScreen({bool isFailsafe = false}) async {
    _failsafeTimer?.cancel();
    if (!mounted) return;

    bool loggedIn = false;
    try {
      final authService = AuthService();
      loggedIn = await authService.isLoggedIn();
    } catch (e) {
      _log('[INIT] Auth check failed: $e');
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => loggedIn 
            ? const OnboardingGuard(child: HomeLayout()) 
            : const ParentLoginScreen(),
      ),
    );
  }

  Future<void> _startInitializationSequence() async {
    final stopwatch = Stopwatch()..start();
    _log('[INIT] 0ms: Sequence started');

    // 1. Give the UI a chance to render the first frame
    await Future.delayed(const Duration(milliseconds: 100));

    try {
      // 2. Firebase with TIMEOUT
      _updateStatus('Connecting to Cloud Security...');
      _log('[INIT] ${stopwatch.elapsedMilliseconds}ms: Firebase start...');
      
      try {
        await Firebase.initializeApp().timeout(const Duration(seconds: 12), onTimeout: () {
          _log('[INIT] WARNING: Cloud connection timed out. Booting in Safe Mode.');
          return Firebase.app(); 
        });
        _log('[INIT] ${stopwatch.elapsedMilliseconds}ms: Cloud storage initialized');
      } catch (fbError) {
        _log('[INIT] WARNING: Cloud initialization skipped: $fbError');
        setState(() => _errorDetails = 'Security Engine: Running offline.');
      }

      // 3. Setup Native
      _updateStatus('Hardening Native Security...');
      _log('[INIT] ${stopwatch.elapsedMilliseconds}ms: Native Handlers start...');
      _setupNativeHandlers();
      
      // 4. Monitoring Provider Prep
      _updateStatus('Starting AI Monitor...');
      final monitor = Provider.of<MonitoringProvider>(context, listen: false);
      
      // IMPORTANT: refreshStatus shouldn't block
      monitor.refreshStatus();
      monitor.startMonitoringServices();

      _updateStatus('System Ready.');
      _log('[INIT] ${stopwatch.elapsedMilliseconds}ms: Done');
      
      await Future.delayed(const Duration(milliseconds: 500)); // Smooth entry
      _navigateToNextScreen();
    } catch (criticalError) {
      _log('[INIT] CRITICAL FAILURE: $criticalError');
      _updateStatus('System Recovery Mode');
      setState(() => _errorDetails = criticalError.toString());
      
      Future.delayed(const Duration(seconds: 3), () => _navigateToNextScreen(isFailsafe: true));
    }
  }

  void _updateStatus(String status) {
    if (mounted) {
      setState(() => _initStatus = status);
    }
  }

  void _log(String message) {
    debugPrint(message);
    LoggingService().log(message);
  }

  void _setupNativeHandlers() {
    TrackingService().initializeHandler((data) {
      final context = navigatorKey.currentContext;
      if (context != null) {
        Provider.of<MonitoringProvider>(context, listen: false).handleAppBlocked(data);
        _pushBlockOverlaySafely(data);
      }
    }, onSmsFailure: (data) {
      debugPrint('SMS FAILURE: ${data["error"]}');
    }, onUserActivity: () {
      final context = navigatorKey.currentContext;
      if (context != null) {
        Provider.of<MonitoringProvider>(context, listen: false).reportActivity();
      }
    });
  }

  bool _isShowingBlockOverlay = false;

  void _pushBlockOverlaySafely(Map<String, dynamic> data, {int attempt = 0}) {
    if (_isShowingBlockOverlay) return;
    if (attempt > 8) return; // max retries

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = navigatorKey.currentState;
      if (state == null) {
        // Navigator not ready yet, retry after a delay
        Future.delayed(const Duration(milliseconds: 250), () {
          _pushBlockOverlaySafely(data, attempt: attempt + 1);
        });
        return;
      }
      try {
        _isShowingBlockOverlay = true;
        state.push(
          MaterialPageRoute(
            builder: (_) => BlockOverlay(
              packageName: data['packageName'] ?? 'Unknown App',
              reason: data['reason'] ?? 'Safety Violation',
              timestamp: DateTime.fromMillisecondsSinceEpoch(
                  data['timestamp'] ?? DateTime.now().millisecondsSinceEpoch),
            ),
          ),
        ).then((_) {
          _isShowingBlockOverlay = false;
        });
      } catch (e) {
        _isShowingBlockOverlay = false;
        debugPrint('[SECURITY] Navigator busy (attempt $attempt), retrying: $e');
        Future.delayed(const Duration(milliseconds: 300), () {
          _pushBlockOverlaySafely(data, attempt: attempt + 1);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.yellow,
      body: Container(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        width: double.infinity,
        height: double.infinity,
        color: Colors.yellow,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shield_moon_rounded, size: 80, color: Colors.black),
              const SizedBox(height: 24),
              const Text(
                'ScrollSafe',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 32),
              Text(
                _initStatus.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black, letterSpacing: 1.5, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
              if (_errorDetails.isNotEmpty) ...[
                const SizedBox(height: 40),
                Text(
                  'DIAGNOSTIC DATA:\n$_errorDetails',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red, fontSize: 10, fontFamily: 'monospace'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
