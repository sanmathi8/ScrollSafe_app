package com.scrollsafe.pro

import android.content.Context
import android.content.SharedPreferences
import android.util.Log
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKeys
import kotlin.concurrent.thread

class SecurityManager(context: Context) {
    private val TAG = "ScrollSafeSecurity"
    
    @Volatile
    private var prefs: SharedPreferences? = null
    
    @Volatile
    private var isInitializing = true

    init {
        // ASYNCHRONOUS INITIALIZATION
        // We move the heavy KeyStore/Encryption calls to a background thread
        // to prevent blocking the Android Main/UI thread.
        thread(start = true, name = "SecurityInitThread") {
            try {
                Log.d(TAG, "[SECURITY] Async initialization starting...")
                
                val masterKeyAlias = MasterKeys.getOrCreate(MasterKeys.AES256_GCM_SPEC)
                val encryptedPrefs = EncryptedSharedPreferences.create(
                    "secured_scrollsafe_prefs",
                    masterKeyAlias,
                    context,
                    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
                )
                
                prefs = encryptedPrefs
                Log.d(TAG, "[SECURITY] Encrypted storage ready.")
            } catch (e: Exception) {
                Log.e(TAG, "[SECURITY] Async encryption failure: ${e.message}")
                Log.w(TAG, "[SECURITY] Falling back to standard storage (Safe Mode).")
                
                try {
                    prefs = context.getSharedPreferences("scrollsafe_prefs_fallback", Context.MODE_PRIVATE)
                } catch (fallbackError: Exception) {
                    Log.e(TAG, "FAILED TO INITIALIZE ANY STORAGE: ${fallbackError.message}")
                }
            } finally {
                isInitializing = false
            }
        }
    }

    private fun waitReady() {
        if (!isInitializing) return
        val start = System.currentTimeMillis()
        while (isInitializing && (System.currentTimeMillis() - start) < 3000) {
            Thread.sleep(50)
        }
    }

    private var hasSynced = false

    fun isReady(): Boolean = !isInitializing && prefs != null

    // V18: Prevent "Block All" race condition on first run
    fun markSynced() {
        hasSynced = true
        prefs?.edit()?.putBoolean("has_synced_initial", true)?.apply()
    }

    private fun checkSynced() {
        if (!hasSynced) {
            hasSynced = prefs?.getBoolean("has_synced_initial", false) ?: false
        }
    }

    fun setMonitoringEnabled(enabled: Boolean) {
        waitReady()
        prefs?.edit()?.putBoolean("is_monitoring", enabled)?.apply() ?: run {
            Log.w(TAG, "Storage not ready, dropped setMonitoringEnabled($enabled)")
        }
    }

    /**
     * Non-blocking: Returns false (SAFE DEFAULT) if not yet initialized.
     */
    fun isMonitoringEnabled(): Boolean {
        waitReady()
        checkSynced()
        // If we haven't synced yet, we stay disabled to give Flutter time to push limits
        if (!hasSynced) return false
        return prefs?.getBoolean("is_monitoring", false) ?: false
    }

    fun setUserWhitelistedApps(apps: Set<String>) {
        waitReady()
        val appsString = apps.joinToString(",")
        prefs?.edit()?.putString("allowed_apps_csv", appsString)?.apply() ?: run {
            Log.w(TAG, "Storage not ready, dropped setUserWhitelistedApps")
        }
        markSynced() // Synchronization confirmed
        Log.d(TAG, "[SYNC] Whitelist updated: ${apps.size} apps.")
    }

    fun getUserWhitelistedApps(): Set<String> {
        waitReady()
        val csv = prefs?.getString("allowed_apps_csv", "") ?: ""
        if (csv.isEmpty()) {
            // V18: Critical System Apps allowed by default even if sync fails
            return setOf(
                "com.android.settings", 
                "com.android.phone", 
                "com.google.android.dialer",
                "com.android.dialer",
                "com.android.contacts"
            )
        }
        return csv.split(",").filter { it.isNotEmpty() }.toSet()
    }

    // NEW: App Limits (Package -> Minutes)
    fun setAppLimits(limits: Map<String, Int>) {
        waitReady()
        val editor = prefs?.edit() ?: return
        // Store as individual keys or a JSON string. 
        // For simplicity in native, we use a prefix.
        limits.forEach { (pkg, limit) ->
            editor.putInt("limit_$pkg", limit)
        }
        editor.apply()
    }

    fun getAppLimit(packageName: String): Int {
        waitReady()
        return prefs?.getInt("limit_$packageName", -1) ?: -1
    }

    // NEW: App Usage (Package -> Minutes)
    fun updateAppUsage(packageName: String, minutes: Int) {
        waitReady()
        prefs?.edit()?.putInt("usage_$packageName", minutes)?.apply()
    }

    fun getAppUsage(packageName: String): Int {
        waitReady()
        return prefs?.getInt("usage_$packageName", 0) ?: 0
    }

    fun setEmergencyUnlock(timestamp: Long) {
        waitReady()
        prefs?.edit()?.putLong("emergency_unlock_until", timestamp)?.apply() ?: run {
            Log.w(TAG, "Storage not ready, dropped setEmergencyUnlock")
        }
    }

    /**
     * Checks if the app is currently in an emergency "unlocked" state.
     */
    fun isEmergencyUnlocked(): Boolean {
        waitReady()
        val unlockUntil = prefs?.getLong("emergency_unlock_until", 0L) ?: 0L
        return System.currentTimeMillis() < unlockUntil
    }

    fun setSecurityFlag(key: String, value: String) {
        prefs?.edit()?.putString(key, value)?.apply()
    }

    fun getSecurityFlag(key: String): String? {
        return prefs?.getString(key, null)
    }
}
