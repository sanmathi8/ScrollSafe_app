package com.scrollsafe.pro

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class ScrollSafeBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || 
            intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            
            Log.d("ScrollSafeBoot", "Device Rebooted. Syncing ScrollSafe state...")
            
            // Log the reboot event to SharedPreferences so Flutter can read it
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val editor = prefs.edit()
            val currentLogs = prefs.getString("flutter.native_logs", "") ?: ""
            val timestamp = java.text.DateFormat.getDateTimeInstance().format(java.util.Date())
            editor.putString("flutter.native_logs", "$currentLogs\n[$timestamp] [SYSTEM] Device Rebooted. Service ready.")
            editor.apply()
            
            // The Accessibility Service will restart automatically if enabled by user.
            // We just ensure our core app state is initialized for the next launch.
        }
    }
}
