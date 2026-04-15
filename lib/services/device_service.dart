import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

enum DeviceBrand { samsung, vivo, oppo, xiaomi, huawei, generic }

class DeviceService {
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  static Future<DeviceBrand> getBrand() async {
    if (!Platform.isAndroid) return DeviceBrand.generic;
    
    final androidInfo = await _deviceInfo.androidInfo;
    final manufacturer = androidInfo.manufacturer.toLowerCase();
    
    if (manufacturer.contains('samsung')) return DeviceBrand.samsung;
    if (manufacturer.contains('vivo')) return DeviceBrand.vivo;
    if (manufacturer.contains('oppo') || manufacturer.contains('realme')) return DeviceBrand.oppo;
    if (manufacturer.contains('xiaomi') || manufacturer.contains('redmi') || manufacturer.contains('poco')) return DeviceBrand.xiaomi;
    if (manufacturer.contains('huawei') || manufacturer.contains('honor')) return DeviceBrand.huawei;
    
    return DeviceBrand.generic;
  }

  static Future<int> getAndroidVersion() async {
    if (!Platform.isAndroid) return 0;
    final androidInfo = await _deviceInfo.androidInfo;
    return androidInfo.version.sdkInt;
  }

  static bool hasBrandGuidance(int sdkInt, DeviceBrand brand) {
    if (sdkInt >= 33) return true; // Android 13+ always needs guidance for sideloaded apps
    
    // Older versions only need brand-specific guides
    return brand != DeviceBrand.generic;
  }
}
