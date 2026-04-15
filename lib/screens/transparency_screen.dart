import 'package:flutter/material.dart';

class TransparencyScreen extends StatelessWidget {
  const TransparencyScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Privacy & Transparency', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(
              title: 'Accessibility Usage',
              icon: Icons.accessibility_new_rounded,
              color: Colors.blueAccent,
              content: 'ScrollSafe uses the Android Accessibility Service to monitor which apps are currently in use. This is strictly required to detect and block access to restricted apps and analyze screen content for safety using AI.',
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: 'Data Collection',
              icon: Icons.data_usage_rounded,
              color: Colors.greenAccent,
              content: 'We collect the following anonymized data to provide protection:\n\n• App Usage Metrics (Duration, Frequency)\n• Blocking Logs (When and why an app was closed)\n• AI Detection Results (Risk scores and categories)\n\nThis data is stored securely and is only accessible by authorized parents.',
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: 'User Control',
              icon: Icons.security_rounded,
              color: Colors.orangeAccent,
              content: 'You are in full control. You can disable monitoring or uninstall the app at any time through the Parent Dashboard. Note that disabling protection may require a Parental PIN.',
            ),
            const SizedBox(height: 40),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Column(
                children: [
                  const Text(
                    'Need Support?',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Our security team is here to help 24/7.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () {}, // Link to email
                    icon: const Icon(Icons.email_outlined, color: Colors.blueAccent),
                    label: const Text('support@scrollsafe.ai', 
                      style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
                  ),
                  const Divider(color: Colors.white10, height: 32),
                  TextButton(
                    onPressed: () {}, // Link to policy
                    child: const Text('View Full Privacy Policy', 
                      style: TextStyle(color: Colors.white38, decoration: TextDecoration.underline)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            const Center(
              child: Text(
                'ScrollSafe V15 Production Build',
                style: TextStyle(color: Colors.white24, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required Color color,
    required String content,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 12),
            Text(
              title,
              style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          content,
          style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.6),
        ),
      ],
    );
  }
}
