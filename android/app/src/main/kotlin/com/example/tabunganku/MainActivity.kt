package com.example.tabunganku

import android.content.ComponentName
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.example.tabunganku/notification_listener"
    private val eventChannelName = "com.example.tabunganku/notification_events"
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onResume() {
        super.onResume()
        GoPayNotificationListenerService.isAppInForeground = true
    }

    override fun onPause() {
        GoPayNotificationListenerService.isAppInForeground = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isPermissionGranted" -> {
                        result.success(isNotificationServiceEnabled())
                    }
                    "openPermissionSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    "isListenerEnabled" -> {
                        result.success(GoPayNotificationListenerService.isEnabled(applicationContext))
                    }
                    "setListenerEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        GoPayNotificationListenerService.setEnabled(applicationContext, enabled)
                        result.success(true)
                    }
                    "getPendingNotifications" -> {
                        val pending = GoPayNotificationListenerService.popPendingNotifications(applicationContext)
                        result.success(pending)
                    }
                    "setPendingMigrationUserId" -> {
                        val oldUserId = call.argument<String>("userId")
                        val prefs = applicationContext.getSharedPreferences("tabunganku_auth_prefs", MODE_PRIVATE)
                        if (oldUserId.isNullOrEmpty()) {
                            prefs.edit().remove("pending_migration_user_id").apply()
                        } else {
                            prefs.edit().putString("pending_migration_user_id", oldUserId).apply()
                        }
                        result.success(true)
                    }
                    "popPendingMigrationUserId" -> {
                        val prefs = applicationContext.getSharedPreferences("tabunganku_auth_prefs", MODE_PRIVATE)
                        val oldUserId = prefs.getString("pending_migration_user_id", null)
                        prefs.edit().remove("pending_migration_user_id").apply()
                        result.success(oldUserId)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    GoPayNotificationListenerService.onNotificationReceived = { payload ->
                        mainHandler.post {
                            events?.success(payload)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    GoPayNotificationListenerService.onNotificationReceived = null
                }
            })
    }

    private fun isNotificationServiceEnabled(): Boolean {
        val componentName = ComponentName(this, GoPayNotificationListenerService::class.java)
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        return flat.split(":").any {
            ComponentName.unflattenFromString(it) == componentName
        }
    }
}
