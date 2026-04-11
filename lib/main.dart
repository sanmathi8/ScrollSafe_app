import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'screens/parent_login_screen.dart';
import 'screens/home_layout.dart';
import 'services/monitoring_provider.dart';
import 'services/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        // Lazy loading to prevent constructor hang on startup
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
    return MaterialApp(
      title: 'ScrollSafe',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme.copyWith(useMaterial3: false),
      home: const SplashScreen(),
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
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // DIAGNOSTIC DELAY: Give the phone 5 seconds to warm up the engine
    await Future.delayed(const Duration(seconds: 5));
    
    bool loggedIn = false;
    try {
      final authService = AuthService();
      loggedIn = await authService.isLoggedIn();
    } catch (e) {
      debugPrint('Auth check error: $e');
      loggedIn = false;
    }
    
    if (!mounted) return;
    
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => loggedIn ? const HomeLayout() : const ParentLoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // DIAGNOSTIC COLOR: If you see YELLOW, the engine is working!
    return Scaffold(
      backgroundColor: Colors.yellow,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.yellow,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_moon_rounded, size: 80, color: Colors.black),
              SizedBox(height: 24),
              Text(
                'ScrollSafe',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'DIAGNOSTIC BOOT...',
                style: TextStyle(color: Colors.black, letterSpacing: 2),
              ),
              SizedBox(height: 40),
              CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
            ],
          ),
        ),
      ),
    );
  }
}
