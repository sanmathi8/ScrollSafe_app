import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ScrollSafe Data Privacy & Terms',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppTheme.primary),
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: '1. Data Collection',
              content: 'ScrollSafe uses on-device AI to process screen content to detect harmful language, cyberbullying, or inappropriate imagery. Data is processed to generate minimal activity logs to assist parental monitoring.',
            ),
            _buildSection(
              title: '2. Privacy & Security',
              content: 'Your privacy is our priority. Personal information is encrypted before transmission. Images processed by OCR and the NLP models are evaluated in real-time and not permanently stored unless specifically requested by the account owner for logging alerts.',
            ),
            _buildSection(
              title: '3. Parental Consent',
              content: 'By registering, you confirm you are the legal guardian of the device user. You accept responsibility for discussing the use of this app with them.',
            ),
            _buildSection(
              title: '4. Abuse & Limitations',
              content: 'ScrollSafe is a monitoring utility, not a replacement for parental guidance. We do not guarantee 100% accuracy of the AI models. The developers are not liable for undetected harmful content.',
            ),
            const SizedBox(height: 40),
            Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('I Understand'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required String content}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
          const SizedBox(height: 8),
          Text(content, style: const TextStyle(height: 1.5, color: Colors.white70)),
        ],
      ),
    );
  }
}
