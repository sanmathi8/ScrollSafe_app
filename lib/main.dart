import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme/app_theme.dart';
import 'screens/parent_login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const ScrollSafeApp());
}

class ScrollSafeApp extends StatelessWidget {
  const ScrollSafeApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScrollSafe',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const ParentLoginScreen(),
    );
  }
}
