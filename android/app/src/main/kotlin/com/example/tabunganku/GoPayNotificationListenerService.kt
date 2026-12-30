package com.example.tabunganku

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

class GoPayNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val PREFS_NAME = "tabunganku_gopay_listener"
        private const val KEY_QUEUE = "pending_notifications"
        private const val KEY_ENABLED = "listener_enabled"

        private val TARGET_PACKAGES = setOf(
            "com.gojek.app",
            "com.gojek.gopay",
            "com.gopay.app"
        )

        var onNotificationReceived: ((Map<String, Any>) -> Unit)? = null
        @Volatile
        var isAppInForeground: Boolean = false

        fun isEnabled(context: Context): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(KEY_ENABLED, true)
        }

        fun setEnabled(context: Context, enabled: Boolean) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean(KEY_ENABLED, enabled).apply()
        }

        fun popPendingNotifications(context: Context): List<Map<String, Any>> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
            val arr = JSONArray(raw)
            val result = mutableListOf<Map<String, Any>>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                result.add(
                    mapOf(
                        "packageName" to obj.optString("packageName"),
                        "title" to obj.optString("title"),
                        "text" to obj.optString("text"),
                        "timestamp" to obj.optLong("timestamp")
                    )
                )
            }
            prefs.edit().putString(KEY_QUEUE, "[]").apply()
            return result
        }

        private fun enqueueNotification(context: Context, data: Map<String, Any>) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
            val arr = JSONArray(raw)
            val obj = JSONObject().apply {
                put("packageName", data["packageName"] as String)
                put("title", data["title"] as String)
                put("text", data["text"] as String)
                put("timestamp", data["timestamp"] as Long)
            }
            arr.put(obj)
            prefs.edit().putString(KEY_QUEUE, arr.toString()).apply()
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        if (!isEnabled(applicationContext)) return

        val packageName = sbn.packageName ?: return
        if (packageName == applicationContext.packageName) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
            ?: extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
            ?: ""

        if (title.isEmpty() && text.isEmpty()) return

        val isGoPayPackage = TARGET_PACKAGES.contains(packageName) ||
            packageName.contains("gopay", ignoreCase = true) ||
            packageName.contains("gojek", ignoreCase = true)
        val mentionsGoPay = title.contains("gopay", ignoreCase = true) ||
            text.contains("gopay", ignoreCase = true)

        if (!isGoPayPackage && !mentionsGoPay) return

        val payload = mapOf<String, Any>(
            "packageName" to packageName,
            "title" to title,
            "text" to text,
            "timestamp" to sbn.postTime
        )

        val callback = onNotificationReceived
        if (isAppInForeground && callback != null) {
            callback(payload)
        } else {
            enqueueNotification(applicationContext, payload)
        }
    }
}
