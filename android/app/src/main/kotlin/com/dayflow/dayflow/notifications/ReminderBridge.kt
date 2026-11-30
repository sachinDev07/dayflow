package com.dayflow.dayflow.notifications

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import com.dayflow.dayflow.MainActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class ReminderBridge(private val activity: MainActivity, messenger: BinaryMessenger) {
    private var permissionResult: MethodChannel.Result? = null
    init {
        MethodChannel(messenger, "com.dayflow.dayflow/reminders").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> { ReminderScheduler.ensureChannel(activity); result.success(ReminderScheduler.allowed(activity)) }
                "timezone" -> result.success(TimeZone.getDefault().id)
                "requestPermission" -> {
                    ReminderScheduler.ensureChannel(activity)
                    if (Build.VERSION.SDK_INT < 33 || activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                        result.success(ReminderScheduler.allowed(activity))
                    } else if (permissionResult != null) {
                        result.error("request_pending", "A permission request is already open", null)
                    } else {
                        permissionResult = result
                        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
                    }
                }
                "openSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                        } else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:${activity.packageName}"))
                        activity.startActivity(intent)
                        result.success(null)
                    } catch (_: Exception) { result.error("settings_unavailable", "Notification settings could not be opened", null) }
                }
                "sync" -> {
                    val force = call.argument<Boolean>("force") ?: false
                    ReminderScheduler.executor.execute {
                        try {
                            val status = ReminderScheduler.sync(activity.applicationContext, force)
                            activity.runOnUiThread { result.success(status) }
                        } catch (_: Exception) {
                            activity.runOnUiThread { result.error("sync_failed", "Reminders could not be refreshed", null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun permissionCompleted(requestCode: Int) {
        if (requestCode != REQUEST) return
        permissionResult?.success(ReminderScheduler.allowed(activity))
        permissionResult = null
    }
    companion object { private const val REQUEST = 7007 }
}
