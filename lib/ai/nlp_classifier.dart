import 'package:tflite_flutter/tflite_flutter.dart';

class NlpClassifier {
  Interpreter? _interpreter;

  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/models/toxic_text_model.tflite');
    } catch (e) {
      print('Failed to load NLP model: $e');
    }
  }

  static const List<String> _safePhrases = [
    'how to kill a process',
    'road kill',
    'kill the engine',
    'hate to break it to you',
    'swear to god',
    'killing time',
  ];

  Future<String> classifyText(String text) async {
    final lowerText = text.toLowerCase();

    // 1. Check for safe phrases first (Context Validation)
    for (var phrase in _safePhrases) {
      if (lowerText.contains(phrase)) return 'Safe';
    }

    if (_interpreter == null) {
      // Fallback to strict keyword matching if AI is offline
      if (lowerText.contains("kill") || lowerText.contains("hate") || lowerText.contains("porn")) {
        return 'Unsafe';
      }
      return 'Safe';
    }
    
    // In a real scenario, we run the TFLite model here.
    // Return 'Unsafe' if threshold > 0.8
    
    if (lowerText.contains("kill") || lowerText.contains("hate")) {
      return 'Unsafe';
    } else if (lowerText.contains("swear")) {
      return 'Warning';
    }
    return 'Safe';
  }


  void dispose() {
    _interpreter?.close();
  }
}
