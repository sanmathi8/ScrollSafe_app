package com.scrollsafe.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import android.provider.Settings
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import androidx.core.app.NotificationCompat
import com.scrollsafe.pro.MainActivity

class ScrollSafeWatchdog : BroadcastReceiver() {

    private val TAG = "ScrollSafeWatchdog"
    private val CHANNEL_ID = "scrollsafe_watchdog"

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.d(TAG, "Watchdog received action: $action")

        if (action == Intent.ACTION_BOOT_COMPLETED || action == "com.scrollsafe.CHECK_HEALTH") {
            checkServiceHealth(context)
        }
    }

    private fun checkServiceHealth(context: Context) {
        try {
            val isEnabled = isAccessibilityServiceEnabled(context)
            Log.d(TAG, "Health Check: Accessibility Service Enabled: $isEnabled")

            if (!isEnabled) {
                // If monitoring is supposed to be ON but service is OFF, notify user
                val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val shouldBeMonitoring = prefs.getBoolean("flutter.is_monitoring", true)

                if (shouldBeMonitoring) {
                    showRecoveryNotification(context)
                    Log.w(TAG, "[RECOVERY] Monitoring is interrupted. Notification sent.")
                }
            } else {
                Log.i(TAG, "[HEALTHY] ScrollSafe Monitoring Service is active.")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in Watchdog health check: ${e.message}")
        }
    }

    private fun isAccessibilityServiceEnabled(context: Context): Boolean {
        val expectedService = "${context.packageName}/${ScrollSafeAccessibilityService::class.java.name}"
        val settingsValue = Settings.Secure.getString(context.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
        return settingsValue?.contains(expectedService) == true
    }

    private fun showRecoveryNotification(context: Context) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Create channel for Android O+
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Service Watchdog",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifications for ensuring safety services are active."
        }
        notificationManager.createNotificationChannel(channel)

        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
        }
        val pendingIntent = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle("⚠️ Protection Interrupted")
            .setContentText("ScrollSafe protection has stopped. Tap to resume monitoring.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        notificationManager.notify(99, notification)
    }
}
