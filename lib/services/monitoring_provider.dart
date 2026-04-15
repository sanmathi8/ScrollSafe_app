import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'tracking_service.dart';
import 'logging_service.dart';
import 'dart:async';
import 'dart:convert';
import 'database_service.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'package:permission_handler/permission_handler.dart';

enum AccessibilityHealth {
  healthy,        // Service is running correctly
  globalDisabled, // Master accessibility toggle in settings is OFF
  serviceDisabled,// Master is ON, but ScrollSafe service is OFF
  notFound,       // Service not indexed by system
  checking        // Initial/Polling state
}

class MonitoringProvider extends ChangeNotifier {
  bool _isMonitoringEnabled = false;
  bool _isSmsEnabled = true;
  bool _isSimPresent = true;
  bool _isOnline = true;
  AccessibilityHealth _health = AccessibilityHealth.checking;
  bool _isAccessibilityEnabled = true;
  bool _isUsageAccessEnabled = true;
  bool _isBatteryOptimizationDisabled = true;
  bool _isOverlayPermissionEnabled = true;
  bool _isNotificationPermissionEnabled = true;
  bool _isSmsPermissionGranted = true;
  bool _isSetupComplete = false;
  bool _bypassActive = false; // Added for PIN override
  DateTime? _lastSosActivation; 
  static const int SOS_COOLDOWN_MINUTES = 10;
  String _currentRiskLabel = "SAFE";
  double _currentRiskScore = 0.0;
  String _emergencyContact = "";
  Set<String> _allowedApps = {};
  List<Map<String, dynamic>> _detectionHistory = [];
  Map<String, dynamic>? _lastScanResult;
  
  // High Security V5 & V11 State
  String? _emergencyPin;
  int _failedPinAttempts = 0;
  DateTime? _pinLockoutUntil;
  Timer? _failsafeTimer;
  int _totalThreatsPrevented = 0;
  Map<String, int> _appUsageMinutes = {};
  Map<String, int> _appLimits = {};
  List<Map<String, int>> _weeklyHistory = [];
  DateTime _lastResetDay = DateTime.now();
  Timer? _usageTimer;
  Timer? _emergencyTickTimer;
  int _consecutiveHealthFailures = 0;
  
  // V14 Hybrid Analytics State
  final DatabaseService _dbService = DatabaseService();
  int _aiDetectionCount = 0;
  int _blockedAttemptCount = 0;
  Timer? _syncTimer;
  DateTime? _lastActivityTime = DateTime.now();
  
  // V17: App Identity State
  bool _isSynchronizing = false;
  Map<String, Map<String, String>> _appIdentities = {}; // pkg -> {name, icon}
  
  bool get isSynchronizing => _isSynchronizing;

  bool get hasPin => _emergencyPin != null && _emergencyPin!.isNotEmpty;
  String? get emergencyPin => _emergencyPin;

  
  String? _currentTopApp;
  DateTime? _sessionStartTime;
  final Map<String, Duration> _todayUsageMap = {};
  final Map<String, DateTime> _lastUsedMap = {};
  final Map<String, double> _appRiskScores = {};
  final Map<String, List<String>> _appRiskReasons = {};
  
  ThemeMode _themeMode = ThemeMode.dark;
  
  final TrackingService _trackingService = TrackingService();
  final LoggingService _logger = LoggingService();
  final Map<String, DateTime> _smsCooldownMap = {};
  StreamSubscription? _connectivitySubscription;
  Timer? _simCheckTimer;

  // Getters
  bool get isMonitoringEnabled => _isMonitoringEnabled;
  bool get isSmsEnabled => _isSmsEnabled;
  bool get isSimPresent => _isSimPresent;
  bool get isOnline => _isOnline;
  AccessibilityHealth get health => _health;
  bool get isAccessibilityEnabled => _isAccessibilityEnabled;
  bool get isUsageAccessEnabled => _isUsageAccessEnabled;
  bool get isBatteryOptimizationDisabled => _isBatteryOptimizationDisabled;
  bool get isOverlayPermissionEnabled => _isOverlayPermissionEnabled;
  bool get isNotificationPermissionEnabled => _isNotificationPermissionEnabled;
  bool get isSmsPermissionGranted => _isSmsPermissionGranted;
  bool get isSetupComplete => _isSetupComplete;
  
  bool get isSosOnCooldown {
    if (_lastSosActivation == null) return false;
    return DateTime.now().difference(_lastSosActivation!).inMinutes < SOS_COOLDOWN_MINUTES;
  }

  int get sosRemainingCooldown {
    if (!isSosOnCooldown) return 0;
    return SOS_COOLDOWN_MINUTES - DateTime.now().difference(_lastSosActivation!).inMinutes;
  }
  String get currentRiskLabel => _currentRiskLabel;
  double get currentRiskScore => _currentRiskScore;
  String get emergencyContact => _emergencyContact;
  Set<String> get allowedApps => _allowedApps;
  List<Map<String, dynamic>> get detectionHistory => _detectionHistory;
  Map<String, dynamic>? get lastScanResult => _lastScanResult;
  String? get currentTopApp => _currentTopApp;
  int get totalThreatsPrevented => _totalThreatsPrevented;
  ThemeMode get themeMode => _themeMode;
  // needsRepair is true if any critical permission is missing post-setup.
  bool get needsRepair {
    if (!_isSetupComplete || _bypassActive) return false;
    
    return !_isAccessibilityEnabled || 
           !_isUsageAccessEnabled || 
           !_isOverlayPermissionEnabled || 
           !_isBatteryOptimizationDisabled ||
           !_isNotificationPermissionEnabled ||
           !_isSmsPermissionGranted;
  }
  
   bool get isPinLocked => _pinLockoutUntil != null && DateTime.now().isBefore(_pinLockoutUntil!);
   int get remainingPinAttempts => (5 - _failedPinAttempts).clamp(0, 5);

  Map<String, int> get appUsageMinutes => _appUsageMinutes;
  List<Map<String, int>> get weeklyHistory => _weeklyHistory;
  DateTime? get emergencyUnlockUntil => _emergencyUnlockUntil;

  /// Returns packages used today, sorted by recency (most recent first)
  List<String> get recentAppPackages {
    final pkgs = _todayUsageMap.keys.toList();
    pkgs.sort((a, b) {
      final timeA = _lastUsedMap[a] ?? DateTime.fromMillisecondsSinceEpoch(0);
      final timeB = _lastUsedMap[b] ?? DateTime.fromMillisecondsSinceEpoch(0);
      return timeB.compareTo(timeA);
    });
    return pkgs;
  }

  // Identity Helpers
  String getAppDisplayName(String pkg) {
    if (_appIdentities.containsKey(pkg)) {
      return _appIdentities[pkg]!['name'] ?? pkg.split('.').last.toUpperCase();
    }
    // Fallback logic
    if (pkg.contains('chrome')) return 'Chrome Browser';
    if (pkg.contains('youtube')) return 'YouTube';
    if (pkg.contains('instagram')) return 'Instagram';
    if (pkg.contains('whatsapp')) return 'WhatsApp';
    return pkg.split('.').last.toUpperCase();
  }

  String? getAppIconBase64(String pkg) {
    return _appIdentities[pkg]?['icon'];
  }

  MonitoringProvider() {
    _loadState();
    _initConnectivity();
  }

  DateTime? _lastActivationTime;

  void startMonitoringServices() {
    if (_simCheckTimer?.isActive ?? false) return;
    _startBackgroundTimers();
    _startFailsafeHealthPolling();
    _startUsageTrackingTicker(); 
    _startWatchdog(); 
    _startAutoSync(); // V14: Real-time data sync
    
    // V17: Hardened System Synchronization
    _handleSecuritySync();
  }

  Future<void> _handleSecuritySync({int retryCount = 0}) async {
    if (retryCount == 0) {
      _isSynchronizing = true;
      notifyListeners();
      await _syncAppIdentities();
    }

    try {
      await _trackingService.setMonitoringEncrypted(_isMonitoringEnabled);
      await _trackingService.setAllowedAppsEncrypted(_allowedApps.toList());
      await _trackingService.updateNativeLimits(_appLimits);
      
      _log('[SYNC] Security synchronization successful after ${retryCount + 1} attempts.');
      _isSynchronizing = false;
      notifyListeners();
    } catch (e) {
      _log('[SYNC] Bridge not ready (Attempt ${retryCount + 1}). Retrying in 2s...');
      if (retryCount < 5) {
        Future.delayed(const Duration(seconds: 2), () => _handleSecuritySync(retryCount: retryCount + 1));
      } else {
        _log('[SYNC] FATAL: Security synchronization failed after 5 attempts.');
        _isSynchronizing = false;
        notifyListeners();
      }
    }
  }

  Future<void> _syncAppIdentities() async {
    try {
      final apps = await _trackingService.getInstalledApps();
      final Map<String, Map<String, String>> newIdentities = {};
      for (final app in apps) {
        final pkg = app['package'];
        if (pkg != null) {
          newIdentities[pkg] = {
            'name': app['name'] ?? 'Unknown',
            'icon': app['icon'] ?? '',
          };
        }
      }
      _appIdentities = newIdentities;
      _log('[SYNC] Successfully cached identities for ${newIdentities.length} apps.');
    } catch (e) {
      _log('[SYNC] Failed to fetch app identities: $e');
    }
  }

  void _startFailsafeHealthPolling() {
    _failsafeTimer?.cancel();
    _failsafeTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (!_isMonitoringEnabled) return;
      if (!_isAccessibilityEnabled) return; 
      
      if (_lastActivationTime != null && 
          DateTime.now().difference(_lastActivationTime!).inSeconds < 15) {
        return;
      }
      
      final status = await _trackingService.checkServiceHealth();
      final prevHealth = _health;
      
      switch (status) {
        case 'HEALTHY': _health = AccessibilityHealth.healthy; break;
        case 'GLOBAL_DISABLED': _health = AccessibilityHealth.globalDisabled; break;
        case 'SERVICE_DISABLED': _health = AccessibilityHealth.serviceDisabled; break;
        case 'NOT_FOUND': _health = AccessibilityHealth.notFound; break;
        default: _health = AccessibilityHealth.serviceDisabled;
      }
      
      _isAccessibilityEnabled = (_health == AccessibilityHealth.healthy);

      if (_health != AccessibilityHealth.healthy) {
        _consecutiveHealthFailures++;
        if (_consecutiveHealthFailures >= 3) {
           _log('[FAILSAFE] Security Service unresponsive ($status). Attempting recovery...');
           _trackingService.setMonitoringEncrypted(_isMonitoringEnabled);
           _trackingService.setAllowedAppsEncrypted(_allowedApps.toList());
           _consecutiveHealthFailures = 0; 
        }
      } else {
        _consecutiveHealthFailures = 0;
      }

      if (_health != prevHealth) notifyListeners();
    });
  }

  void _startWatchdog() {
    Timer.periodic(const Duration(seconds: 10), (timer) async {
       if (!_isMonitoringEnabled) return;
       
       final status = await _trackingService.checkServiceHealth();
       final healthy = (status == 'HEALTHY');
       if (_isAccessibilityEnabled != healthy) {
         _isAccessibilityEnabled = healthy;
         if (healthy) _bypassActive = false; 
         notifyListeners();
       }
    });
  }

  void setBypass(bool active) {
    _bypassActive = active;
    notifyListeners();
  }

  void _initConnectivity() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      _isOnline = !results.contains(ConnectivityResult.none);
      notifyListeners();
    });
  }

  void _startBackgroundTimers() {
    _simCheckTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      final present = await _trackingService.isSimPresent();
      final batteryOk = await _trackingService.checkBatteryPermission();
      final overlayOk = await _trackingService.checkOverlayPermission();
      
      bool changed = false;
      if (_isSimPresent != present) { _isSimPresent = present; changed = true; }
      if (_isBatteryOptimizationDisabled != batteryOk) { _isBatteryOptimizationDisabled = batteryOk; changed = true; }
      if (_isOverlayPermissionEnabled != overlayOk) { _isOverlayPermissionEnabled = overlayOk; changed = true; }
      
      if (changed) notifyListeners();
    });
    
    _usageTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      final status = await _trackingService.checkServiceHealth();
      final healthy = (status == 'HEALTHY');
      if (_isAccessibilityEnabled != healthy) {
        _isAccessibilityEnabled = healthy;
        notifyListeners();
      }

      if (!_isMonitoringEnabled) return;

      final topApp = await _trackingService.getTopApp();
      if (topApp != 'Unknown' && topApp.isNotEmpty) {
        _updateUsage(topApp);
      }
    });

    _trackingService.isSimPresent().then((present) {
      _isSimPresent = present;
      notifyListeners();
    });
    _trackingService.checkBatteryPermission().then((ok) {
      _isBatteryOptimizationDisabled = ok;
      notifyListeners();
    });
    _trackingService.checkOverlayPermission().then((ok) {
      _isOverlayPermissionEnabled = ok;
      notifyListeners();
    });
    _trackingService.checkServiceHealth().then((status) {
      _isAccessibilityEnabled = (status == 'HEALTHY');
      notifyListeners();
    });
  }

  Future<void> requestBatteryOptimization() async {
    await _trackingService.requestBatteryPermission();
    _isBatteryOptimizationDisabled = await _trackingService.checkBatteryPermission();
    notifyListeners();
  }

  Future<void> requestOverlayPermission() async {
    await _trackingService.requestOverlayPermission();
    _isOverlayPermissionEnabled = await _trackingService.checkOverlayPermission();
    notifyListeners();
  }

  void _startAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      if (_isOnline) {
        await syncWithBackend();
      }
    });
  }

  Future<void> syncWithBackend() async {
    try {
      final unsynced = await _dbService.getUnsyncedData();
      final logs = unsynced['logs'] as List<Map<String, dynamic>>;
      if (logs.isEmpty && unsynced['ai_detections'] == 0 && unsynced['blocked_attempts'] == 0) return;

      final authService = AuthService();
      final currentUser = await authService.getCurrentUser();
      if (currentUser == null) return;

      final payload = {
        'user_id': currentUser['id'],
        'logs': logs.map((l) => {
          'package_name': l['package_name'],
          'duration_seconds': l['duration_seconds'],
          'timestamp': l['timestamp'],
        }).toList(),
        'ai_detections_count': unsynced['ai_detections'],
        'blocked_attempts_count': unsynced['blocked_attempts'],
      };

      final response = await ApiClient.post('/api/usage/sync', payload);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final ids = logs.map((l) => l['id'] as int).toList();
          await _dbService.markAsSynced(ids);
          _log('[SYNC] Successfully pushed ${logs.length} logs to cloud.');
        }
      }
    } on TimeoutException {
      _log('[SYNC] Connection timed out. Data queued locally.');
    } on SocketException {
       _log('[SYNC] No internet connection. Data queued locally.');
    } catch (e) {
      _log('[SYNC] Background synchronization failed: $e');
    }
  }

  void reportActivity() {
    _lastActivityTime = DateTime.now();
  }

  bool get isIdle => _lastActivityTime != null && 
                     DateTime.now().difference(_lastActivityTime!).inMinutes >= 2;

  void _updateUsage(String packageName) {
    if (isIdle) return; // Ignore idle time (V14)
    
    final now = DateTime.now();
    _lastUsedMap[packageName] = now;
    if (_currentTopApp != packageName) {
      if (_currentTopApp != null && _sessionStartTime != null) {
        final duration = now.difference(_sessionStartTime!);
        _todayUsageMap[_currentTopApp!] = (_todayUsageMap[_currentTopApp!] ?? Duration.zero) + duration;
      }
      _currentTopApp = packageName;
      _sessionStartTime = now;
      _saveUsage();
    }
    notifyListeners();
  }

  Future<void> _saveUsage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usageToSave = <String, int>{};
      _todayUsageMap.forEach((key, value) => usageToSave[key] = value.inSeconds);
      final lastUsedToSave = <String, String>{};
      _lastUsedMap.forEach((key, value) => lastUsedToSave[key] = value.toIso8601String());
      await prefs.setString('today_usage_map', jsonEncode(usageToSave));
      await prefs.setString('last_used_map', jsonEncode(lastUsedToSave));
    } catch (e) {
      debugPrint('Error saving usage: $e');
    }
  }

  Duration getTodayUsage(String pkg) => _todayUsageMap[pkg] ?? Duration.zero;

  DateTime? getLastUsed(String pkg) => _lastUsedMap[pkg];

  Duration getCurrentSessionDuration() {
    if (_sessionStartTime == null) return Duration.zero;
    return DateTime.now().difference(_sessionStartTime!);
  }

  String getAppRiskLabel(String pkg) {
    final score = _appRiskScores[pkg] ?? 0.0;
    if (score > 70) return "HIGH";
    if (score > 30) return "MEDIUM";
    return "SAFE";
  }

  List<String> getAppRiskReasons(String pkg) => _appRiskReasons[pkg] ?? [];

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _simCheckTimer?.cancel();
    _usageTimer?.cancel();
    _failsafeTimer?.cancel();
    super.dispose();
  }

  DateTime? _emergencyUnlockUntil;
  Timer? _emergencyTimer;

  bool get isEmergencyUnlocked => _emergencyUnlockUntil != null && 
                                  DateTime.now().isBefore(_emergencyUnlockUntil!);

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isSetupComplete = prefs.getBool('is_setup_complete') ?? false;
      _emergencyPin = prefs.getString('emergency_pin');
      _failedPinAttempts = prefs.getInt('failed_pin_attempts') ?? 0;
      
      final lockoutStr = prefs.getString('pin_lockout_until');
      if (lockoutStr != null) {
        _pinLockoutUntil = DateTime.parse(lockoutStr);
      }
      
      final weeklyJson = prefs.getString('weekly_history') ?? '[]';
      _weeklyHistory = List<Map<String, dynamic>>.from(jsonDecode(weeklyJson))
          .map((m) => Map<String, int>.from(m))
          .toList();
          
      final emergencyStr = prefs.getString('emergency_unlock_until_v14');
      if (emergencyStr != null) {
        _emergencyUnlockUntil = DateTime.parse(emergencyStr);
        _startEmergencyCountdown();
      }

      if (!prefs.containsKey('is_monitoring')) {
        _isMonitoringEnabled = true;
        await prefs.setBool('is_monitoring', true);
      } else {
        _isMonitoringEnabled = prefs.getBool('is_monitoring') ?? true;
      }

      _isSmsEnabled = prefs.getBool('is_sms_enabled') ?? true;
      _emergencyContact = prefs.getString('emergency_contact') ?? "";
      _totalThreatsPrevented = prefs.getInt('total_threats_prevented') ?? 0;

      if (!prefs.containsKey('allowed_apps')) {
        _allowedApps = {
          'com.android.chrome',
          'com.android.settings',
          'com.android.dialer',
          'com.google.android.dialer',
          'com.android.contacts',
          'com.android.calculator2',
          'com.google.android.calculator', 
          'com.android.camera',
          'com.google.android.GoogleCamera', 
          'com.android.mms',
          'com.google.android.apps.messaging',
          // Additional safety launchers and dialers
          'com.sec.android.app.launcher',
          'com.huawei.android.launcher',
          'com.miui.home',
          'com.oppo.launcher',
          'com.vivo.launcher',
          'com.bbk.launcher2',
          'com.android.launcher3',
          'com.google.android.apps.nexuslauncher'
        };
        await prefs.setStringList('allowed_apps', _allowedApps.toList());
      } else {
        _allowedApps = (prefs.getStringList('allowed_apps') ?? []).toSet();
      }
      
      // MANDATORY SAFETY RULES: Ensure critical apps are ALWAYS allowed
      _allowedApps.addAll({
        'com.android.settings',
        'com.android.dialer',
        'com.google.android.dialer',
        'com.android.contacts',
        'com.android.mms',
        'com.google.android.apps.messaging'
      });
      
      final themeIndex = prefs.getInt('theme_mode') ?? ThemeMode.dark.index;
      _themeMode = ThemeMode.values[themeIndex];
      
      final usageJson = prefs.getString('today_usage_map') ?? '{}';
      final lastUsedJson = prefs.getString('last_used_map') ?? '{}';
      final Map<String, dynamic> rawUsage = jsonDecode(usageJson);
      final Map<String, dynamic> rawLastUsed = jsonDecode(lastUsedJson);
      rawUsage.forEach((key, value) => _todayUsageMap[key] = Duration(seconds: value));
      rawLastUsed.forEach((key, value) => _lastUsedMap[key] = DateTime.parse(value));

      notifyListeners();
    } catch (e) {
      debugPrint('MonitoringProvider loadState error: $e');
    }
  }

  Future<void> setEmergencyPin(String pin) async {
    _emergencyPin = pin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('emergency_pin', pin);
    notifyListeners();
  }

  Future<bool> verifyEmergencyPin(String pin) async {
    if (isPinLocked) return false;

    if (pin == _emergencyPin) {
      _failedPinAttempts = 0;
      _pinLockoutUntil = null;
      await _savePinState();
      return true;
    } else {
      _failedPinAttempts++;
      if (_failedPinAttempts >= 5) {
        _pinLockoutUntil = DateTime.now().add(const Duration(minutes: 15));
        _log('[SECURITY] PIN LOCKOUT: 15 minutes enforced.');
      }
      await _savePinState();
      notifyListeners();
      return false;
    }
  }

  Future<void> _savePinState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('failed_pin_attempts', _failedPinAttempts);
    if (_pinLockoutUntil != null) {
      await prefs.setString('pin_lockout_until', _pinLockoutUntil!.toIso8601String());
    } else {
      await prefs.remove('pin_lockout_until');
    }
  }

  Future<void> activateEmergencyUnlock() async {
    _emergencyUnlockUntil = DateTime.now().add(const Duration(minutes: 5));
    await _trackingService.setEmergencyUnlock(5 * 60);
    _emergencyTimer?.cancel();
    _emergencyTimer = Timer(const Duration(minutes: 5), () {
      _emergencyUnlockUntil = null;
      notifyListeners();
    });
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
  }

  Future<void> refreshStatus() async {
    final status = await _trackingService.checkServiceHealth();
    
    switch (status) {
      case 'HEALTHY': _health = AccessibilityHealth.healthy; break;
      case 'GLOBAL_DISABLED': _health = AccessibilityHealth.globalDisabled; break;
      case 'SERVICE_DISABLED': _health = AccessibilityHealth.serviceDisabled; break;
      case 'NOT_FOUND': _health = AccessibilityHealth.notFound; break;
    }
    
    _isAccessibilityEnabled = (_health == AccessibilityHealth.healthy);
    _isUsageAccessEnabled = await _trackingService.checkUsagePermission();
    _isBatteryOptimizationDisabled = await _trackingService.checkBatteryPermission();
    _isOverlayPermissionEnabled = await _trackingService.checkOverlayPermission();
    
    // Check SMS and Notifications via permission_handler
    final pkgs = await [
      Permission.sms,
      Permission.notification,
    ].request(); // request() also checks current status safely
    
    _isSmsPermissionGranted = pkgs[Permission.sms] == PermissionStatus.granted;
    _isNotificationPermissionEnabled = pkgs[Permission.notification] == PermissionStatus.granted;

    notifyListeners();
  }

  void openAccessibilitySettings() {
    _trackingService.openAccessibilitySettings();
  }

  Future<void> requestUsageAccess() async {
    await _trackingService.requestUsagePermission();
    await refreshStatus();
  }

  Future<void> requestNotificationPermission() async {
    await Permission.notification.request();
    await refreshStatus();
  }

  Future<void> requestSmsPermission() async {
    await Permission.sms.request();
    await refreshStatus();
  }

  Future<void> logout() async {
    _isSetupComplete = false;
    _isMonitoringEnabled = false;
    _health = AccessibilityHealth.checking;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_setup_complete', false);
    await prefs.setBool('is_monitoring', false);
    await _trackingService.setMonitoringEncrypted(false);
    notifyListeners();
  }

  Future<void> setSetupComplete(bool value) async {
    _isSetupComplete = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_setup_complete', value);
    notifyListeners();
  }

  Future<void> setMonitoring(bool value) async {
    _isMonitoringEnabled = value;
    if (value) {
      _lastActivationTime = DateTime.now();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_monitoring', value);
    await _trackingService.setMonitoringEncrypted(value);
    notifyListeners();
  }

  Future<void> setSmsEnabled(bool value) async {
    _isSmsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_sms_enabled', value);
    notifyListeners();
  }

  Future<void> setEmergencyContact(String contact) async {
    _emergencyContact = contact;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('emergency_contact', contact);
    notifyListeners();
  }

  Future<void> setAllowedApps(Set<String> apps) async {
    _allowedApps = apps;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('allowed_apps', apps.toList());
    await _trackingService.setAllowedAppsEncrypted(apps.toList());
    notifyListeners();
  }

  Future<void> toggleAppAllowance(String packageName) async {
    if (_allowedApps.contains(packageName)) {
      _allowedApps.remove(packageName);
    } else {
      _allowedApps.add(packageName);
    }
    await setAllowedApps(_allowedApps);
  }

  void addScanResult(Map<String, dynamic> result) {
    final pkg = result['packageName'] ?? 'unknown';
    final reason = result['reason'] ?? 'Unsafe content detected';
    final score = result['risk_score'] ?? 25.0;
    
    _aiDetectionCount++;
    _dbService.incrementAiDetection();

    final name = getAppDisplayName(pkg);
    final icon = getAppIconBase64(pkg);
    
    _lastScanResult = result;
    // Harmonize keys for UI
    final harmonized = {
      ...result,
      'app_name': name,
      'app_icon': icon,
      'risk_level': result['risk_level'] ?? 'Medium',
      'risk_score': score,
      'detected_issue': reason,
      'timestamp': result['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
    };
    
    _detectionHistory.insert(0, harmonized);
    _appRiskScores[pkg] = (_appRiskScores[pkg] ?? 0.0) + score;
    _appRiskReasons.putIfAbsent(pkg, () => []).add(reason);
    _calculateGlobalRisk();
    notifyListeners();
  }

  void _calculateGlobalRisk() {
    double blockScore = (_detectionHistory.where((d) => d['risk_level'] == 'High').length * 10).toDouble();
    double ocrScore = (_detectionHistory.where((d) => d['risk_level'] == 'Medium').length * 15).toDouble();
    _currentRiskScore = (blockScore * 0.4 + ocrScore * 0.3).clamp(0, 100);
    
    // NEW V14 HYBRID FORMULA
    // Unsafe Score = (AI harmful detections × 1.0) + (Blocked attempts × 0.5)
    _currentRiskScore = (_aiDetectionCount * 1.0 + _blockedAttemptCount * 0.5).clamp(0, 100);
    
    _currentRiskLabel = _currentRiskScore > 70 ? "HIGH" : (_currentRiskScore > 30 ? "MEDIUM" : "SAFE");
  }

  bool canSendSms(String key) {
    if (!_smsCooldownMap.containsKey(key)) return true;
    final lastSent = _smsCooldownMap[key]!;
    return DateTime.now().difference(lastSent).inMinutes >= 5;
  }

  void markSmsSent(String key) {
    _smsCooldownMap[key] = DateTime.now();
  }

  void handleAppBlocked(Map<String, dynamic> data) {
    _blockedAttemptCount++;
    _dbService.incrementBlockedAttempt();
    _totalThreatsPrevented++;
    _saveThreats();

    final String reasonType = data['reasonType'] ?? 'UNAUTHORIZED_APP';
    final String packageName = data['packageName'] ?? 'unknown';
    
    String riskLevel = 'Medium';
    double riskScore = 30.0;
    
    if (reasonType == 'HARMFUL_CONTENT') {
      riskLevel = 'High';
      riskScore = 80.0;
    } else if (reasonType == 'UNAUTHORIZED_APP') {
      riskLevel = 'Medium';
      riskScore = 20.0;
    } else if (reasonType == 'TIME_LIMIT_EXCEEDED') {
      riskLevel = 'Low';
      riskScore = 10.0;
    } else if (reasonType == 'SECURITY_SETTINGS_LOCKED') {
      riskLevel = 'High';
      riskScore = 50.0;
    }

    addScanResult({
      'packageName': packageName,
      'reason': data['reason'] ?? 'Unauthorized App Usage',
      'reasonType': reasonType,
      'timestamp': data['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
      'risk_level': riskLevel,
      'risk_score': riskScore,
      'detected_issue': reasonType.replaceAll('_', ' '),
    });
  }

  Future<void> _saveThreats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('total_threats_prevented', _totalThreatsPrevented);
  }

  void _startUsageTrackingTicker() {
    _usageTimer?.cancel();
    _usageTimer = Timer.periodic(const Duration(seconds: 10), (timer) async { // Faster ticker for precision
      if (!_isMonitoringEnabled) return;
      if (isIdle) return; // V14: Ignore idle time

      _checkMidnightReset();

      final topApp = await _trackingService.getTopApp();
      if (topApp != null && topApp != 'unknown') {
        _log('[USAGE] Incrementing usage for $topApp');
        
        // Log to SQLite buffer
        await _dbService.logUsage(topApp, 10);
        
        _appUsageMinutes[topApp] = (_appUsageMinutes[topApp] ?? 0) + 1; // Approx
        // We'll use more precise tracking for the todayUsageMap
        _todayUsageMap[topApp] = (_todayUsageMap[topApp] ?? Duration.zero) + const Duration(seconds: 10);
        
        final usage = _appUsageMinutes[topApp]!;
        
        // Sync usage to native for offline enforcement
        _trackingService.updateNativeUsage(topApp, usage);

        // SMART ALERTS (V14: 90min Tier)
        if (usage == 90) {
           _log('[INTELLIGENCE] Excessive usage detected for $topApp (90 mins)');
           addScanResult({
             'packageName': topApp,
             'app_name': topApp.split('.').last.toUpperCase(),
             'reason': 'Excessive usage warning (90m reached)',
             'risk_level': 'Medium',
             'risk_score': 30.0,
             'detected_issue': 'High Usage Pattern',
           });
        }

        // Check if limit reached
        if (_appLimits.containsKey(topApp)) {
          final limit = _appLimits[topApp]!;
          if (_appUsageMinutes[topApp]! >= limit) {
             _log('[USAGE] Time limit hit for $topApp ($limit min)');
             handleAppBlocked({
               'packageName': topApp,
               'reason': 'Daily Time Limit Reached ($limit min)',
               'timestamp': DateTime.now().millisecondsSinceEpoch,
             });
          }
        }
        _saveUsageData();
        notifyListeners();
      }
    });
  }

  void _checkMidnightReset() {
    final now = DateTime.now();
    if (now.day != _lastResetDay.day) {
      _log('[USAGE] Midnight Reset Triggered. Archiving stats to history.');
      // Keep last 7 days
      _weeklyHistory.insert(0, Map.from(_appUsageMinutes));
      if (_weeklyHistory.length > 7) _weeklyHistory.removeLast();
      
      _appUsageMinutes.clear();
      _lastResetDay = now;
      _saveUsageData();
      notifyListeners();
    }
  }

  Future<void> _saveUsageData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_usage_minutes', jsonEncode(_appUsageMinutes));
    await prefs.setString('app_limits', jsonEncode(_appLimits));
    await prefs.setString('weekly_history', jsonEncode(_weeklyHistory));
    await prefs.setString('last_reset_day', _lastResetDay.toIso8601String());
    if (_emergencyPin != null) {
      await prefs.setString('emergency_pin', _emergencyPin!);
    }
    if (_emergencyUnlockUntil != null) {
      await prefs.setString('emergency_unlock_until_v14', _emergencyUnlockUntil!.toIso8601String());
    } else {
      await prefs.remove('emergency_unlock_until_v14');
    }
  }

  void _startEmergencyCountdown() {
    _emergencyTickTimer?.cancel();
    _emergencyTickTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isEmergencyUnlocked) {
        timer.cancel();
        _emergencyUnlockUntil = null;
        _saveUsageData();
        _trackingService.setEmergencyUnlock(0); // Tell native to re-lock
        notifyListeners();
      } else {
        notifyListeners(); // Update countdown UI
      }
    });
  }

  Future<bool> triggerEmergencyUnlock(int minutes) async {
    if (isSosOnCooldown) return false;
    
    _lastSosActivation = DateTime.now();
    _emergencyUnlockUntil = DateTime.now().add(Duration(minutes: minutes));
    await _saveUsageData();
    await _trackingService.setEmergencyUnlock(minutes * 60);
    _startEmergencyCountdown();
    notifyListeners();
    return true;
  }

  void setAppLimit(String packageName, int minutes) {
    _appLimits[packageName] = minutes;
    _saveUsageData();
    _trackingService.updateNativeLimits(_appLimits);
    notifyListeners();
  }

  void removeAppLimit(String packageName) {
    _appLimits.remove(packageName);
    _saveUsageData();
    _trackingService.updateNativeLimits(_appLimits);
    notifyListeners();
  }

  int getUsage(String packageName) => _appUsageMinutes[packageName] ?? 0;
  int? getLimit(String packageName) => _appLimits[packageName];

  void _log(String message) {
    debugPrint(message);
    _logger.log(message);
  }
}
