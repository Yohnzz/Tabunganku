package com.example.tabunganku

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.tabunganku/auth_prefs"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val prefs = applicationContext.getSharedPreferences(
                    "tabunganku_auth_prefs",
                    MODE_PRIVATE
                )
                when (call.method) {
                    "setPendingMigrationUserId" -> {
                        val oldUserId = call.argument<String>("userId")
                        if (oldUserId.isNullOrEmpty()) {
                            prefs.edit().remove("pending_migration_user_id").apply()
                        } else {
                            prefs.edit().putString("pending_migration_user_id", oldUserId).apply()
                        }
                        result.success(true)
                    }
                    "popPendingMigrationUserId" -> {
                        val oldUserId = prefs.getString("pending_migration_user_id", null)
                        prefs.edit().remove("pending_migration_user_id").apply()
                        result.success(oldUserId)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
