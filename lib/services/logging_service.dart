import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

class LoggingService {
  static final LoggingService _instance = LoggingService._internal();
  factory LoggingService() => _instance;
  LoggingService._internal();

  File? _logFile;
  final int _maxSizeBytes = 5 * 1024 * 1024; // 5MB
  final int _maxDays = 7;

  Future<void> init() async {
    final directory = await getApplicationDocumentsDirectory();
    final path = '${directory.path}/scrollsafe_debug.log';
    _logFile = File(path);
    
    if (!await _logFile!.exists()) {
      await _logFile!.create();
    }
    
    await _performCleanup();
  }

  Future<void> log(String message, {String level = 'INFO'}) async {
    if (_logFile == null) await init();
    
    final timestamp = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
    final logEntry = '[$timestamp] [$level] $message\n';
    
    try {
      await _logFile!.writeAsString(logEntry, mode: FileMode.append);
      await _checkSizeAndCleanup();
    } catch (e) {
      print('Logging error: $e');
    }
  }

  Future<void> _checkSizeAndCleanup() async {
    if (_logFile != null && await _logFile!.length() > _maxSizeBytes) {
      await log('Log size exceeded 5MB. Performing emergency cleanup...', level: 'SYSTEM');
      // Simple strategy: Clear the file if it gets too big (or we could rotate)
      // For now, let's keep it simple as per requirement.
      await _logFile!.writeAsString('--- LOG RESTARTED DUE TO SIZE LIMIT ---\n');
    }
  }

  Future<void> _performCleanup() async {
    // In a simple text file, '7 days' is harder to manage unless we parse everything.
    // A better approach for a production-grade single file is to check the last modified date
    // or just wipe if it's too old.
    
    if (_logFile != null && await _logFile!.exists()) {
      final lastModified = await _logFile!.lastModified();
      final difference = DateTime.now().difference(lastModified).inDays;
      
      if (difference >= _maxDays) {
        await _logFile!.writeAsString('--- LOG RESTARTED DUE TO 7-DAY LIMIT ---\n');
      }
    }
  }

  Future<String> getLogs() async {
    if (_logFile == null) await init();
    if (await _logFile!.exists()) {
      return await _logFile!.readAsString();
    }
    return 'No logs found.';
  }

  Future<void> clearLogs() async {
    if (_logFile != null && await _logFile!.exists()) {
      await _logFile!.writeAsString('');
    }
  }

  Future<void> shareLogs() async {
    if (_logFile == null) await init();
    if (await _logFile!.exists()) {
      final xFile = XFile(_logFile!.path);
      await Share.shareXFiles([xFile], text: 'ScrollSafe Technical Logs');
    }
  }
}
