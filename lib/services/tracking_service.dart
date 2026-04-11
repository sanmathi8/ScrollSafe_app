import 'package:flutter/services.dart';

class TrackingService {
  static const MethodChannel _channel = MethodChannel('com.scrollsafe/tracking');

  Future<bool> checkUsagePermission() async {
    try {
      final bool granted = await _channel.invokeMethod('checkUsagePermission');
      return granted;
    } on PlatformException catch (e) {
      print("Failed to check permission: '${e.message}'.");
      return false;
    }
  }

  Future<void> requestUsagePermission() async {
    try {
      await _channel.invokeMethod('requestUsagePermission');
    } on PlatformException catch (e) {
      print("Failed to request permission: '${e.message}'.");
    }
  }

  Future<String> getTopApp() async {
    try {
      final String topApp = await _channel.invokeMethod('getTopApp');
      return topApp;
    } on PlatformException catch (e) {
      print("Failed to get top app: '${e.message}'.");
      return 'Unknown';
    }
  }

  Future<bool> startScreenCaptureService() async {
    try {
      final bool started = await _channel.invokeMethod('startScreenCaptureService');
      return started;
    } on PlatformException catch (e) {
      print("Failed to start screen capture: '${e.message}'.");
      return false;
    }
  }

  Future<void> goToHome() async {
    try {
      await _channel.invokeMethod('goToHome');
    } on PlatformException catch (e) {
      print("Failed to go to home: '${e.message}'.");
    }
  }
}
