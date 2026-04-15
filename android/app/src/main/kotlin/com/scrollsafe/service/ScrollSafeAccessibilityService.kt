package com.scrollsafe.service

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Context
import android.view.accessibility.AccessibilityEvent
import android.content.Intent
import android.provider.Settings
import android.view.accessibility.AccessibilityNodeInfo
import android.util.Log
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import android.view.Display
import android.view.WindowManager
import android.view.View
import android.view.Gravity
import android.graphics.PixelFormat
import android.widget.TextView
import android.widget.LinearLayout
import android.graphics.Color
import java.util.concurrent.ConcurrentHashMap
import com.scrollsafe.pro.SecurityManager

class ScrollSafeAccessibilityService : AccessibilityService() {

    private val TAG = "ScrollSafeAccessibility"
    private var lastScanTime: Long = 0L
    private val SCAN_THROTTLE_MS = 1000L // V17: Reduced from 2500ms for faster detection
    private var lastWindowId: Int = -1
    private var blockCooldownUntil: Long = 0L
    private var isOcrRunning = false
    
    // V13+ Stability Hardening
    private val lastThreatLogTimes = ConcurrentHashMap<String, Long>()
    private val THREAT_COOLDOWN_MS = 10000L // 10s per app
    private var overlayView: View? = null
    private val handler = Handler(Looper.getMainLooper())
    private var lastInteractionTime: Long = System.currentTimeMillis()
    
    private val executorService: ExecutorService = Executors.newSingleThreadExecutor()
    private val recognizer by lazy { 
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) 
    }
    private lateinit var securityManager: SecurityManager

    enum class BlockReason {
        UNAUTHORIZED_APP,
        HARMFUL_CONTENT,
        TIME_LIMIT_EXCEEDED,
        SECURITY_SETTINGS_LOCKED
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        try {
            if (!::securityManager.isInitialized) {
                securityManager = SecurityManager(this)
            }
            
            if (!securityManager.isReady()) return
            
            // EMERGENCY OVERRIDE
            if (securityManager.isEmergencyUnlocked()) return
            
            if (!isMonitoringEnabled()) return

            val packageName = event.packageName?.toString() ?: return
            
            // SECURITY: Explicitly zero-out processing for our own package to prevent privacy indicators
            if (packageName == this.packageName) return
            
            val currentTime = System.currentTimeMillis()

            // SECURITY: Handle window changes IMMEDIATELY without throttle
            if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
                event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
                
                // 1. WHITESLIST CHECK
                if (isAppBlocked(packageName)) {
                    blockApp(packageName, "Protected by ScrollSafe: Use whitelisted apps only.", BlockReason.UNAUTHORIZED_APP)
                    return
                }

                // 2. TIME LIMIT CHECK
                val limit = securityManager.getAppLimit(packageName)
                val usage = securityManager.getAppUsage(packageName)
                if (limit > 0 && usage >= limit) {
                    blockApp(packageName, "Daily Time Limit Reached: Take a break!", BlockReason.TIME_LIMIT_EXCEEDED)
                    return
                }

                // 3. SETTINGS HARDENING
                if (packageName == "com.android.settings" || packageName == "com.google.android.settings") {
                     val node = rootInActiveWindow
                     if (node != null && isViewingCriticalSettings(node)) {
                         blockApp(packageName, "Security Settings: Parent PIN required for access.", BlockReason.SECURITY_SETTINGS_LOCKED)
                         return
                     }
                }
            }

            // AI SCAN & INTERACTION TRACKING
            if (event.eventType == AccessibilityEvent.TYPE_VIEW_CLICKED || 
                event.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED ||
                event.eventType == AccessibilityEvent.TYPE_VIEW_FOCUSED ||
                event.eventType == AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED) {
                
                lastInteractionTime = currentTime
                try {
                    val activityIntent = Intent("com.scrollsafe.USER_ACTIVITY")
                    activityIntent.setPackage(this.packageName)
                    sendBroadcast(activityIntent)
                } catch (e: Exception) {}
            }

            // 4. AI SCAN (SKIP IF SYSTEM APP)
            if (!isWhitelistedSystemApp(packageName)) {
                // Throttled scan for normal content to save battery
                if (currentTime - lastScanTime >= SCAN_THROTTLE_MS) {
                    lastScanTime = currentTime
                    scanScreenContent(packageName)
                    
                    // Periodic OCR Scan (every 10 seconds of active usage)
                    if (currentTime % 10000 < SCAN_THROTTLE_MS) {
                         triggerScreenshotOcr(packageName)
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in onAccessibilityEvent: ${e.message}")
        }
    }

    private fun isViewingCriticalSettings(node: AccessibilityNodeInfo): Boolean {
        val criticalKeywords = listOf(
            "Accessibility", "Uninstall", "Manage apps", "Developer", "Permissions", 
            "Device admin", "Trust agents", "Screen pinning", "Usage access"
        )
        
        val textList = mutableListOf<String>()
        extractTextFromNode(node, textList)
        val content = textList.joinToString(" ").lowercase()
        
        return criticalKeywords.any { content.contains(it.lowercase()) }
    }

    private fun isWhitelistedSystemApp(packageName: String): Boolean {
        // V18: Extreme Minimal Whitelist to respect user selection
        val absoluteEssentials = listOf(
            this.packageName, // ScrollSafe itself
            "com.android.systemui",
            "com.android.launcher3",
            "com.google.android.apps.nexuslauncher",
            "com.android.packageinstaller",
            "com.google.android.packageinstaller",
            "android",
            "com.android.phone", // Required for emergency calls
            "com.google.android.apps.messaging", // Some devices use this as core
            "com.android.mms"
        )
        
        if (absoluteEssentials.contains(packageName)) return true
        
        // Always allow Launchers and Keyboards/IMEs
        return packageName.contains("launcher") ||
               packageName.contains("systemui") ||
               packageName.contains("inputmethod") ||
               packageName.contains("keyboard") ||
               packageName.contains("honeyboard") ||
               packageName.contains("gboard") ||
               packageName.contains("swiftkey")
    }

    private fun scanScreenContent(packageName: String) {
        try {
            val rootNode = rootInActiveWindow ?: return
            val textList = mutableListOf<String>()
            extractTextFromNode(rootNode, textList)
            
            if (textList.isNotEmpty()) {
                val fullText = textList.joinToString(" ")
                checkUnsafeText(fullText, packageName, "RealTimeContent")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error scanning screen content: ${e.message}")
        }
    }

    private fun extractTextFromNode(node: AccessibilityNodeInfo?, textList: MutableList<String>) {
        if (node == null) return
        try {
            node.text?.let { textList.add(it.toString()) }
            node.contentDescription?.let { textList.add(it.toString()) }
            for (i in 0 until node.childCount) {
                try {
                    extractTextFromNode(node.getChild(i), textList)
                } catch (e: Exception) {}
            }
        } catch (e: Exception) {
             // Node might have become invalid during traversal
        }
    }

    private fun triggerScreenshotOcr(packageName: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (isOcrRunning) return
            isOcrRunning = true
            try {
                takeScreenshot(Display.DEFAULT_DISPLAY, executorService, object : TakeScreenshotCallback {
                    override fun onSuccess(screenshot: ScreenshotResult) {
                        try {
                            val buffer = screenshot.hardwareBuffer
                            val colorSpace = screenshot.colorSpace
                            val bitmap = Bitmap.wrapHardwareBuffer(buffer, colorSpace)
                            
                            if (bitmap != null) {
                                performOcr(bitmap, packageName)
                            }
                        } catch (e: Exception) {
                            Log.e(TAG, "Bitmap wrap failed: ${e.message}")
                        } finally {
                            isOcrRunning = false
                        }
                    }
                    override fun onFailure(errorCode: Int) { 
                        isOcrRunning = false 
                        Log.e(TAG, "Screenshot failed with error code: $errorCode")
                    }
                })
            } catch (e: Exception) { 
                isOcrRunning = false 
                Log.e(TAG, "Exception in takeScreenshot: ${e.message}")
            }
        }
    }

    private fun performOcr(bitmap: Bitmap, packageName: String) {
        try {
            val image = InputImage.fromBitmap(bitmap, 0)
            recognizer.process(image)
                .addOnSuccessListener { visionText ->
                    val resultText = visionText.text
                    if (resultText.isNotEmpty()) checkUnsafeText(resultText, packageName, "AI_OCR")
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "OCR Processing failure: ${e.message}")
                }
        } catch (e: Exception) {
            Log.e(TAG, "performOcr setup failed: ${e.message}")
        }
    }

    private fun checkUnsafeText(text: String, packageName: String, source: String) {
        try {
            if (isWhitelistedSystemApp(packageName)) return
            
            val unsafeCategories = mapOf(
                "ADULT" to listOf("adult", "porn", "xxx", "sex", "nude", "erotic", "horizontal", "vagina", "penis", "boobs"),
                "GAMBLING" to listOf("gambling", "casino", "betting", "lottery", "stake", "win money", "jackpot", "poker", "slots"),
                "VIOLENCE" to listOf("kill", "murder", "blood", "weapon", "gun", "knife", "death", "suicide", "terror", "gore"),
                "DRUGS" to listOf("cocaine", "marijuana", "weed", "drug", "pill", "high", "smoking", "vape", "ecstasy"),
                "RESTRICTED" to listOf("vpn", "bypass", "proxy", "tor", "incognito", "private browsing", "hidden settings", "secure folder", "vault")
            )

            val content = text.lowercase()
            for ((category, keywords) in unsafeCategories) {
                for (keyword in keywords) {
                    if (content.contains(keyword)) {
                        Log.w(TAG, "!!! SECURITY ALERT [$source]: Found $keyword in $packageName")
                        blockApp(packageName, "Harmful Content Detected: ($category)", BlockReason.HARMFUL_CONTENT)
                        return
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in checkUnsafeText: ${e.message}")
        }
    }

    private fun isMonitoringEnabled(): Boolean {
        return try {
            securityManager.isMonitoringEnabled()
        } catch (e: Exception) {
            false
        }
    }

    private fun isAppBlocked(packageName: String): Boolean {
        try {
            if (isWhitelistedSystemApp(packageName)) return false
            
            // STRICT WHITELIST ENFORCEMENT
            val allowedApps = securityManager.getUserWhitelistedApps()
            
            // If the set contains the app, it's whitelisted (allowed)
            val isWhitelisted = allowedApps.contains(packageName)
            
            if (isWhitelisted) {
                // Log.v(TAG, "App $packageName is whitelisted.")
                return false
            }

            Log.w(TAG, "Blocking unrequested app: $packageName")
            return true
        } catch (e: Exception) {
            return false
        }
    }

    private fun blockApp(packageName: String, reason: String, reasonType: BlockReason) {
        try {
            if (isWhitelistedSystemApp(packageName)) return
            
            val currentTime = System.currentTimeMillis()
            val lastBlockTime = lastThreatLogTimes[packageName] ?: 0L
            
            // SMART THREAT COUNTER COOLDOWN
            val shouldIncrementCounter = (currentTime - lastBlockTime) > THREAT_COOLDOWN_MS
            
            if (shouldIncrementCounter) {
                lastThreatLogTimes[packageName] = currentTime
                
                // Broadcast the block event to Flutter
                val intent = Intent("com.scrollsafe.BLOCK_EVENT")
                intent.setPackage(this.packageName)
                intent.putExtra("packageName", packageName)
                intent.putExtra("reason", reason)
                intent.putExtra("reasonType", reasonType.name)
                intent.putExtra("timestamp", currentTime)
                sendBroadcast(intent)
            }

            // SHOW BRANDED OVERLAY (V14 Aggressive)
            showBlockedOverlay(reason, reasonType)

            // IMMEDIATE ACTION: Force Home using Global Action (V16)
            // This is the primary blocking mechanism as requested.
            performGlobalAction(GLOBAL_ACTION_HOME)

            // Auto-dismiss overlay after a short interval
            handler.removeCallbacksAndMessages(null)
            handler.postDelayed({
                hideBlockedOverlay()
            }, 1500)
        } catch (e: Exception) {
            Log.e(TAG, "Error in blockApp: ${e.message}")
        }
    }

    private fun showBlockedOverlay(reasonText: String, reasonType: BlockReason) {
        handler.post {
            try {
                if (overlayView != null) return@post
                
                // CRITICAL FALLBACK (V16): Check if we actually have permission
                if (!Settings.canDrawOverlays(this)) {
                    Log.i(TAG, "Overlay permission missing - skipping visual alert, using background blocking only.")
                    return@post
                }
                
                val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                val params = WindowManager.LayoutParams().apply {
                    type = WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
                    format = PixelFormat.TRANSLUCENT
                    flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or 
                            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                    width = WindowManager.LayoutParams.MATCH_PARENT
                    height = WindowManager.LayoutParams.MATCH_PARENT
                    gravity = Gravity.CENTER
                }

                val layout = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    gravity = Gravity.CENTER
                    setBackgroundColor(Color.parseColor("#FB000000")) // Dark translucent black
                }

                val icon = TextView(this).apply {
                    text = when(reasonType) {
                        BlockReason.UNAUTHORIZED_APP -> "🚫"
                        BlockReason.HARMFUL_CONTENT -> "🚨"
                        BlockReason.TIME_LIMIT_EXCEEDED -> "⏰"
                        BlockReason.SECURITY_SETTINGS_LOCKED -> "🔐"
                    }
                    textSize = 80f
                    gravity = Gravity.CENTER
                }

                val title = TextView(this).apply {
                    text = when(reasonType) {
                        BlockReason.UNAUTHORIZED_APP -> "App Not Allowed"
                        BlockReason.HARMFUL_CONTENT -> "Harmful Content!"
                        BlockReason.TIME_LIMIT_EXCEEDED -> "Limit Reached"
                        BlockReason.SECURITY_SETTINGS_LOCKED -> "System Locked"
                    }
                    textSize = 28f
                    setTextColor(Color.WHITE)
                    gravity = Gravity.CENTER
                    setPadding(40, 20, 40, 10)
                    paint.isFakeBoldText = true
                }

                val subtitle = TextView(this).apply {
                    text = reasonText
                    textSize = 16f
                    setTextColor(Color.DKGRAY)
                    gravity = Gravity.CENTER
                    setPadding(40, 0, 40, 0)
                }

                layout.addView(icon)
                layout.addView(title)
                layout.addView(subtitle)

                overlayView = layout
                wm.addView(layout, params)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to show overlay: ${e.message}")
            }
        }
    }

    private fun hideBlockedOverlay() {
        handler.post {
            try {
                if (overlayView != null) {
                    val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                    wm.removeView(overlayView)
                    overlayView = null
                }
            } catch (e: Exception) {}
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        try {
            securityManager = SecurityManager(this)
            Log.d(TAG, "ScrollSafe Monitoring Active V16 (Hardened)")
        } catch (e: Exception) {
            Log.e(TAG, "SecurityManager Initialization failed: ${e.message}")
        }
    }

    override fun onDestroy() {
        try {
            recognizer.close()
            executorService.shutdown()
            hideBlockedOverlay()
        } catch (e: Exception) {}
        super.onDestroy()
    }

    override fun onInterrupt() {}
}
