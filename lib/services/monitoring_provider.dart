import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MonitoringProvider extends ChangeNotifier {
  bool _isMonitoringEnabled = false;
  List<Map<String, dynamic>> _detectionHistory = [];
  Map<String, dynamic>? _lastScanResult;

  bool get isMonitoringEnabled => _isMonitoringEnabled;
  List<Map<String, dynamic>> get detectionHistory => _detectionHistory;
  Map<String, dynamic>? get lastScanResult => _lastScanResult;

  MonitoringProvider() {
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isMonitoringEnabled = prefs.getBool('is_monitoring') ?? false;
      notifyListeners();
    } catch (e) {
      debugPrint('MonitoringProvider loadState error: $e');
    }
  }

  Future<void> setMonitoring(bool value) async {
    _isMonitoringEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_monitoring', value);
    notifyListeners();
  }

  void addScanResult(Map<String, dynamic> result) {
    _lastScanResult = result;
    
    // Add to top of history
    _detectionHistory.insert(0, result);
    
    // Keep history limited to 50 items for memory
    if (_detectionHistory.length > 50) {
      _detectionHistory.removeLast();
    }
    
    notifyListeners();
  }
}
