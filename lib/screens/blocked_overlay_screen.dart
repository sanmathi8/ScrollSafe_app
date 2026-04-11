import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:flutter/services.dart';

class BlockedOverlayScreen extends StatelessWidget {
  final String appName;
  final String detectedIssue;

  const BlockedOverlayScreen({
    Key? key,
    required this.appName,
    required this.detectedIssue,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Opaque block
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.block,
                color: AppTheme.secondary,
                size: 120,
              ),
              const SizedBox(height: 32),
              Text(
                'ACCESS RESTRICTED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.secondary,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Harmful content detected in $appName.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: AppTheme.secondary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.secondary.withOpacity(0.5)),
                ),
                child: Text(
                  'Reason: $detectedIssue',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.secondary),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  // Simulate exit app returning to launch / parent dashboard
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.exit_to_app),
                label: const Text('Return to Home'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.secondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                   SystemNavigator.pop();
                },
                style: OutlinedButton.styleFrom(
                   side: const BorderSide(color: Colors.white24),
                   padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Force Quit App', style: TextStyle(color: Colors.white)),
              )
            ],
          ),
        ),
      ),
    );
  }
}
