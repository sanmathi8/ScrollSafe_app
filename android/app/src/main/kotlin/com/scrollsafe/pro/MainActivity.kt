package com.scrollsafe.pro

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.usage.UsageStatsManager
import android.app.usage.UsageStats
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.provider.Settings
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.util.Log
import android.os.Build
import android.os.Handler
import android.os.Looper
import kotlin.concurrent.thread
import com.scrollsafe.service.ScrollSafeAccessibilityService

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.scrollsafe/tracking"
    private var methodChannel: MethodChannel? = null
    private val lastSmsSentMap = mutableMapOf<String, Long>()
    private val SMS_COOLDOWN_MS = 10 * 60 * 1000L // Standardized to 10 Minutes
    private var securityManager: SecurityManager? = null
    private val uiHandler = Handler(Looper.getMainLooper())

    private val blockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            try {
                if (intent?.action == "com.scrollsafe.BLOCK_EVENT") {
                    val packageName = intent.getStringExtra("packageName")
                    val reason = intent.getStringExtra("reason") ?: "Direct monitoring intervention"
                    val reasonType = intent.getStringExtra("reasonType") ?: "UNKNOWN"
                    val timestamp = intent.getLongExtra("timestamp", System.currentTimeMillis())
                    
                    Log.d("MainActivity", "Block event received for: $packageName ($reasonType)")
                    
                    // 1. Notify Flutter safely
                    uiHandler.post {
                        methodChannel?.invokeMethod("onAppBlocked", mapOf(
                            "packageName" to packageName,
                            "reason" to reason,
                            "reasonType" to reasonType,
                            "timestamp" to timestamp
                        ))
                    }
                    
                    // 2. Bring app to foreground
                    val launchIntent = packageManager.getLaunchIntentForPackage(context?.packageName ?: packageName!!)
                    launchIntent?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                    context?.startActivity(launchIntent)
                    
                    // 3. Send SMS if enabled
                    sendSMSIfEnabled(packageName, reason)
                } else if (intent?.action == "com.scrollsafe.USER_ACTIVITY") {
                    uiHandler.post {
                        methodChannel?.invokeMethod("onUserActivity", null)
                    }
                }
            } catch (e: Exception) {
                Log.e("MainActivity", "Error in blockReceiver: ${e.message}")
            }
        }
    }


    private fun sendSMSIfEnabled(blockedPackage: String?, reason: String?) {
        try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val isSmsEnabled = prefs.getBoolean("flutter.is_sms_enabled", true)
            val emergencyContact = prefs.getString("flutter.emergency_contact", "") ?: ""
            
            if (isSmsEnabled && emergencyContact.isNotEmpty()) {
                val currentTime = System.currentTimeMillis()
                val lastSent = lastSmsSentMap[blockedPackage ?: "global"] ?: 0L
                
                if (currentTime - lastSent >= SMS_COOLDOWN_MS) {
                    val message = "ScrollSafe Alert: App Blocked: $blockedPackage. Reason: $reason. Time: ${java.text.DateFormat.getDateTimeInstance().format(java.util.Date())}"
                    sendSMS(emergencyContact, message)
                    lastSmsSentMap[blockedPackage ?: "global"] = currentTime
                } else {
                    Log.d("MainActivity", "SMS Cooldown active for: $blockedPackage")
                }
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Error in sendSMSIfEnabled: ${e.message}")
        }
    }

    private fun getSecurityManagerSafely(): SecurityManager? {
        synchronized(this) {
            if (securityManager != null) return securityManager

            return try {
                Log.d("MainActivity", "[SECURITY] Starting Async SecurityManager...")
                val manager = SecurityManager(this)
                securityManager = manager
                manager
            } catch (e: Throwable) {
                Log.e("MainActivity", "FATAL: Security Bridge Exception: ${e.message}")
                null
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "checkUsagePermission" -> {
                        result.success(checkUsageStatsPermission())
                    }
                    "requestUsagePermission" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "checkAccessibilityPermission" -> {
                        result.success(isAccessibilityServiceEnabled())
                    }
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }
                    "getTopApp" -> {
                        result.success(getTopAppPackageName())
                    }
                    "getInstalledApps" -> {
                        thread {
                            try {
                                val apps = getInstalledApps()
                                uiHandler.post { result.success(apps) }
                            } catch (e: Exception) {
                                uiHandler.post { result.error("LOAD_FAILED", e.message, null) }
                            }
                        }
                    }
                    "sendSms" -> {
                        val phone = call.argument<String>("phone")
                        val message = call.argument<String>("message")
                        if (phone != null && message != null) {
                            sendSMS(phone, message)
                            result.success(true)
                        } else {
                            result.error("INVALID_ARGUMENTS", "Phone or message is null", null)
                        }
                    }
                    "goToHome" -> {
                        val homeIntent = Intent(Intent.ACTION_MAIN)
                        homeIntent.addCategory(Intent.CATEGORY_HOME)
                        homeIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        startActivity(homeIntent)
                        result.success(true)
                    }
                    "isSimPresent" -> {
                        result.success(isSimPresent())
                    }
                    "setMonitoring" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val manager = getSecurityManagerSafely()
                        if (manager != null) {
                            manager.setMonitoringEnabled(enabled)
                            result.success(true)
                        } else {
                            result.error("SECURITY_INIT_ERROR", "Bridge not available", null)
                        }
                    }
                    "setAllowedApps" -> {
                        val apps = call.argument<List<String>>("apps")?.toSet() ?: setOf()
                        val manager = getSecurityManagerSafely()
                        if (manager != null) {
                            manager.setUserWhitelistedApps(apps)
                            result.success(true)
                        } else {
                            result.error("SECURITY_INIT_ERROR", "Bridge not available", null)
                        }
                    }
                    "setAppLimits" -> {
                        val limits = call.argument<Map<String, Int>>("limits") ?: mapOf()
                        val manager = getSecurityManagerSafely()
                        if (manager != null) {
                            manager.setAppLimits(limits)
                            result.success(true)
                        } else {
                            result.error("SECURITY_INIT_ERROR", "Bridge not available", null)
                        }
                    }
                    "updateUsage" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        val minutes = call.argument<Int>("minutes") ?: 0
                        val manager = getSecurityManagerSafely()
                        if (manager != null && pkg.isNotEmpty()) {
                            manager.updateAppUsage(pkg, minutes)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "setEmergencyUnlock" -> {
                        val durationMs = call.argument<Number>("durationMs")?.toLong() ?: (5 * 60 * 1000L)
                        val manager = getSecurityManagerSafely()
                        if (manager != null) {
                            val until = System.currentTimeMillis() + durationMs
                            manager.setEmergencyUnlock(until)
                            Log.i("MainActivity", "[SECURITY] Emergency Bypass enabled until: $until")
                            result.success(true)
                        } else {
                            result.error("SECURITY_INIT_ERROR", "Security bridge not found", null)
                        }
                    }
                    "checkBatteryOptimization" -> {
                        result.success(isIgnoringBatteryOptimizations())
                    }
                    "requestBatteryOptimization" -> {
                        requestIgnoreBatteryOptimizations()
                        result.success(null)
                    }
                    "checkOverlayPermission" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "requestOverlayPermission" -> {
                        val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                        startActivity(intent)
                        result.success(null)
                    }
                    "checkServiceHealth" -> {
                        result.success(checkServiceHealthStatus())
                    }
                    "setScreenSecurity" -> {
                        val secure = call.argument<Boolean>("secure") ?: false
                        toggleScreenSecurity(secure)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e("MainActivity", "MethodChannel Error: ${e.message}")
                result.error("UNEXPECTED_ERROR", e.message, null)
            }
        }
        
        registerReceivers()
    }

    private fun toggleScreenSecurity(secure: Boolean) {
        try {
            uiHandler.post {
                if (secure) {
                    window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                    Log.d("MainActivity", "Screen Security ENABLED (FLAG_SECURE)")
                } else {
                    window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                    Log.d("MainActivity", "Screen Security DISABLED")
                }
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to toggle screen security: ${e.message}")
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBatteryOptimizations() {
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = android.net.Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (e: Exception) {
            // Fallback for some devices
            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            startActivity(intent)
        }
    }

    private fun checkServiceHealthStatus(): String {
        try {
            val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as android.view.accessibility.AccessibilityManager
            
            val isMasterEnabled = Settings.Secure.getInt(contentResolver, Settings.Secure.ACCESSIBILITY_ENABLED, 0) == 1
            if (!isMasterEnabled) return "GLOBAL_DISABLED"

            val installedServices = am.getInstalledAccessibilityServiceList()
            val isInstalled = installedServices.any { 
                it.resolveInfo.serviceInfo.packageName == packageName && 
                it.resolveInfo.serviceInfo.name.contains("ScrollSafeAccessibilityService") 
            }
            if (!isInstalled) return "NOT_FOUND"

            val enabledServices = am.getEnabledAccessibilityServiceList(android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            val isActive = enabledServices.any { 
                it.resolveInfo.serviceInfo.packageName == packageName && 
                it.resolveInfo.serviceInfo.name.contains("ScrollSafeAccessibilityService") 
            }
            
            return if (isActive) "HEALTHY" else "SERVICE_DISABLED"
        } catch (e: Exception) {
            Log.e("MainActivity", "Error checking service health: ${e.message}")
            return "UNKNOWN"
        }
    }

    private fun registerReceivers() {
        try {
            val filter = IntentFilter().apply {
                addAction("com.scrollsafe.BLOCK_EVENT")
                addAction("com.scrollsafe.USER_ACTIVITY")
            }
            
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(blockReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(blockReceiver, filter)
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to register blockReceiver: ${e.message}")
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(blockReceiver)
        } catch (e: Exception) {
            Log.w("MainActivity", "Receiver not registered or already unregistered")
        }
        super.onDestroy()
    }

    private fun checkUsageStatsPermission(): Boolean {
        return try {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as android.app.AppOpsManager
            val mode = appOps.checkOpNoThrow(
                android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(),
                packageName
            )
            mode == android.app.AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            false
        }
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        try {
            val isMasterEnabled = Settings.Secure.getInt(contentResolver, Settings.Secure.ACCESSIBILITY_ENABLED, 0) == 1
            if (!isMasterEnabled) return false

            val expectedService = "$packageName/${ScrollSafeAccessibilityService::class.java.name}"
            val settingsValue = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            
            if (settingsValue?.contains(expectedService) == true) return true

            val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as android.view.accessibility.AccessibilityManager
            val enabledServices = am.getEnabledAccessibilityServiceList(android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            
            return enabledServices.any { 
                it.resolveInfo.serviceInfo.packageName == packageName && 
                it.resolveInfo.serviceInfo.name == ScrollSafeAccessibilityService::class.java.name
            }
        } catch (e: Exception) {
            return false
        }
    }

    private fun getTopAppPackageName(): String {
        return try {
            val usageStatsManager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val endTime = System.currentTimeMillis()
            val beginTime = endTime - 1000 * 60 
            
            val statsList = usageStatsManager.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, beginTime, endTime)
            if (statsList.isNullOrEmpty()) return "unknown"
            
            var topApp: String = "unknown"
            var lastTimeUsed: Long = 0L
            for (stats in statsList) {
                if (stats.lastTimeUsed > lastTimeUsed) {
                    lastTimeUsed = stats.lastTimeUsed
                    topApp = stats.packageName
                }
            }
            topApp
        } catch (e: Exception) {
            "unknown"
        }
    }

    private fun getInstalledApps(): List<Map<String, String>> {
        val pm = packageManager
        val apps = pm.getInstalledApplications(PackageManager.GET_META_DATA)
        val appList = mutableListOf<Map<String, String>>()
        
        for (app in apps) {
            try {
                // Only include apps that can be launched
                if (pm.getLaunchIntentForPackage(app.packageName) != null) {
                    val appMap = mapOf(
                        "name" to (pm.getApplicationLabel(app).toString()),
                        "package" to app.packageName,
                        "icon" to getAppIconAsBase64(app.packageName)
                    )
                    appList.add(appMap)
                }
            } catch (e: Exception) {
                Log.e("MainActivity", "Error getting app info for ${app.packageName}: ${e.message}")
            }
        }
        return appList
    }

    private fun getAppIconAsBase64(packageName: String): String {
        return try {
            val icon = packageManager.getApplicationIcon(packageName)
            val bitmap = if (icon is android.graphics.drawable.BitmapDrawable) {
                icon.bitmap
            } else {
                val width = if (icon.intrinsicWidth > 0) icon.intrinsicWidth else 1
                val height = if (icon.intrinsicHeight > 0) icon.intrinsicHeight else 1
                val b = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val canvas = android.graphics.Canvas(b)
                icon.setBounds(0, 0, canvas.width, canvas.height)
                icon.draw(canvas)
                b
            }
            
            // Scale to 96x96 for performance as per user requirement
            val scaledBitmap = Bitmap.createScaledBitmap(bitmap, 96, 96, true)
            val outputStream = java.io.ByteArrayOutputStream()
            scaledBitmap.compress(Bitmap.CompressFormat.PNG, 80, outputStream) // 80 quality for balance
            android.util.Base64.encodeToString(outputStream.toByteArray(), android.util.Base64.NO_WRAP)
        } catch (e: Exception) {
            Log.w("MainActivity", "Failed to load icon for $packageName")
            ""
        }
    }

    private fun sendSMS(phoneNumber: String, message: String) {
        try {
            // Permission check
            if (checkSelfPermission(android.Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
                Log.e("MainActivity", "SMS Permission denied. Cannot send emergency alert.")
                methodChannel?.invokeMethod("onSmsFailure", mapOf(
                    "error" to "Permission Denied",
                    "phone" to phoneNumber
                ))
                return
            }

            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                this.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
            
            smsManager.sendTextMessage(phoneNumber, null, message, null, null)
            Log.d("MainActivity", "Emergency alert SMS sent to $phoneNumber")
        } catch (e: Exception) {
            Log.e("MainActivity", "CRITICAL: SMS delivery failed: ${e.message}")
            uiHandler.post {
                methodChannel?.invokeMethod("onSmsFailure", mapOf(
                    "error" to (e.message ?: "Unknown hardware error"),
                    "phone" to phoneNumber
                ))
            }
        }
    }

    private fun isSimPresent(): Boolean {
        return try {
            val telephonyManager = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
            telephonyManager.simState == TelephonyManager.SIM_STATE_READY
        } catch (e: Exception) {
            false
        }
    }
}
