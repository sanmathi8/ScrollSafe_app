import 'package:flutter/services.dart';
import 'dart:async';

class TrackingService {
  static const MethodChannel _channel = MethodChannel('com.scrollsafe/tracking');
  static const Duration _timeout = Duration(seconds: 15);

  Future<bool> checkUsagePermission() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkUsagePermission').timeout(_timeout);
      return granted ?? false;
    } on PlatformException catch (e) {
      print("Failed to check permission: '${e.message}'.");
      return false;
    } catch (e) {
      print("Unknown failure in checkUsagePermission: $e");
      return false;
    }
  }

  Future<void> requestUsagePermission() async {
    try {
      await _channel.invokeMethod('requestUsagePermission').timeout(_timeout);
    } on PlatformException catch (e) {
      print("Failed to request permission: '${e.message}'.");
    } catch (e) {
       print("Unknown failure in requestUsagePermission: $e");
    }
  }

  Future<bool> checkAccessibilityPermission() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkAccessibilityPermission').timeout(_timeout);
      return granted ?? false;
    } on PlatformException catch (e) {
      print("Failed to check accessibility permission: '${e.message}'.");
      return false;
    } catch (e) {
      print("Unknown failure in checkAccessibilityPermission: $e");
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings').timeout(_timeout);
    } on PlatformException catch (e) {
      print("Failed to open accessibility settings: '${e.message}'.");
    } catch (e) {
      print("Unknown failure in openAccessibilitySettings: $e");
    }
  }

  Future<List<Map<String, String>>> getInstalledApps() async {
    try {
      final List<dynamic>? apps = await _channel.invokeMethod<List<dynamic>>('getInstalledApps').timeout(_timeout);
      if (apps == null) return [];
      return apps.map((app) => Map<String, String>.from(app)).toList();
    } on PlatformException catch (e) {
      print("Failed to get installed apps: '${e.message}'.");
      return [];
    } catch (e) {
      print("Unknown failure in getInstalledApps: $e");
      return [];
    }
  }

  Future<bool> sendRealSms(String phone, String message) async {
    try {
      final bool? sent = await _channel.invokeMethod<bool>('sendSms', {
        'phone': phone,
        'message': message,
      }).timeout(_timeout);
      return sent ?? false;
    } on PlatformException catch (e) {
      print("Failed to send real SMS: '${e.message}'.");
      return false;
    } catch (e) {
      print("Unknown failure in sendRealSms: $e");
      return false;
    }
  }

  Future<String> getTopApp() async {
    try {
      final String? topApp = await _channel.invokeMethod<String>('getTopApp').timeout(const Duration(seconds: 3));
      return topApp ?? 'unknown';
    } on PlatformException catch (e) {
      print("Failed to get top app: '${e.message}'.");
      return 'unknown';
    } catch (e) {
      print("Unknown failure in getTopApp: $e");
      return 'unknown';
    }
  }

  Future<void> goToHome() async {
    try {
      await _channel.invokeMethod('goToHome').timeout(_timeout);
    } on PlatformException catch (e) {
      print("Failed to go to home: '${e.message}'.");
    } catch (e) {
      print("Unknown failure in goToHome: $e");
    }
  }

  Future<bool> isSimPresent() async {
    try {
      final bool? present = await _channel.invokeMethod<bool>('isSimPresent').timeout(_timeout);
      return present ?? false;
    } on PlatformException catch (e) {
      print("Failed to check SIM status: '${e.message}'.");
      return false;
    } catch (e) {
      print("Unknown failure in isSimPresent: $e");
      return false;
    }
  }

  Future<void> setMonitoringEncrypted(bool enabled) async {
    try {
      await _channel.invokeMethod('setMonitoring', {'enabled': enabled}).timeout(_timeout);
    } on PlatformException catch (e) {
      print("Failed to set encrypted monitoring: '${e.message}'.");
    } catch (e) {
       print("Unknown failure in setMonitoringEncrypted: $e");
    }
  }

  Future<void> setAllowedAppsEncrypted(List<String> apps) async {
    try {
      await _channel.invokeMethod('setAllowedApps', {'apps': apps}).timeout(_timeout);
    } on PlatformException catch (e) {
      print("Failed to set encrypted allowed apps: '${e.message}'.");
    } catch (e) {
       print("Unknown failure in setAllowedAppsEncrypted: $e");
    }
  }

  Future<void> updateNativeLimits(Map<String, int> limits) async {
    try {
      await _channel.invokeMethod('setAppLimits', {'limits': limits}).timeout(_timeout);
    } catch (e) {
      print("Failed to update native limits: $e");
    }
  }

  Future<void> updateNativeUsage(String packageName, int minutes) async {
    try {
      await _channel.invokeMethod('updateUsage', {
        'package': packageName,
        'minutes': minutes
      }).timeout(_timeout);
    } catch (e) {
      print("Failed to update native usage: $e");
    }
  }

  Future<bool> setEmergencyUnlock(int durationSeconds) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('setEmergencyUnlock', {
        'durationMs': durationSeconds * 1000,
      }).timeout(_timeout);
      return success ?? false;
    } on PlatformException catch (e) {
      print("Failed to set emergency unlock: '${e.message}'.");
      return false;
    } catch (e) {
      print("Unknown failure in setEmergencyUnlock: $e");
      return false;
    }
  }

  Future<String> checkServiceHealth() async {
    try {
      final String? status = await _channel.invokeMethod<String>('checkServiceHealth').timeout(const Duration(seconds: 5));
      return status ?? 'UNKNOWN';
    } on PlatformException catch (e) {
      print("Failed to check service health: '${e.message}'.");
      return 'UNKNOWN';
    } catch (e) {
      print("Unknown failure in checkServiceHealth: $e");
      return 'UNKNOWN';
    }
  }

  Future<bool> checkBatteryPermission() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkBatteryOptimization').timeout(_timeout);
      return granted ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> requestBatteryPermission() async {
    try {
      await _channel.invokeMethod('requestBatteryOptimization').timeout(_timeout);
    } catch (e) {}
  }

  Future<bool> checkOverlayPermission() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkOverlayPermission').timeout(_timeout);
      return granted ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission').timeout(_timeout);
    } catch (e) {}
  }

  Future<void> setScreenSecurity(bool secure) async {
    try {
      await _channel.invokeMethod('setScreenSecurity', {'secure': secure});
    } catch (e) {
      print("Failed to set screen security: $e");
    }
  }

  void initializeHandler(
    Function(Map<String, dynamic>) onAppBlocked, {
    Function(Map<String, dynamic>)? onSmsFailure,
    Function()? onUserActivity,
  }) {
    _channel.setMethodCallHandler((MethodCall call) async {
      try {
        switch (call.method) {
          case 'onAppBlocked':
            final Map<String, dynamic> arguments = Map<String, dynamic>.from(call.arguments);
            onAppBlocked(arguments);
            break;
          case 'onSmsFailure':
            if (onSmsFailure != null) {
              final Map<String, dynamic> arguments = Map<String, dynamic>.from(call.arguments);
              onSmsFailure(arguments);
            }
            break;
          case 'onUserActivity':
            if (onUserActivity != null) {
              onUserActivity();
            }
            break;
          default:
            print('Unrecognized method: ${call.method}');
        }
      } catch (e) {
        print("Error in Platform handler: $e");
      }
    });
  }

}
