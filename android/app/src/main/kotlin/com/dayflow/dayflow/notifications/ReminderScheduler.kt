package com.dayflow.dayflow.notifications

import android.Manifest
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import com.dayflow.dayflow.MainActivity
import com.dayflow.dayflow.R
import java.util.concurrent.Executors

object ReminderScheduler {
    const val CHANNEL = "dayflow_task_reminders"
    const val ACTION = "com.dayflow.dayflow.REMIND"
    val executor = Executors.newSingleThreadExecutor()
    private const val PREFS = "reminder_registrations"

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Task reminders", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "Reminders you choose for your DAYFLOW tasks"
                    lockscreenVisibility = Notification.VISIBILITY_PRIVATE
                }
            )
        }
    }

    fun allowed(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        val permission = Build.VERSION.SDK_INT < 33 || context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        return permission && manager.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 || manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    private fun operation(context: Context, id: String, at: Long = 0): PendingIntent =
        PendingIntent.getBroadcast(context, 0, Intent(context, ReminderReceiver::class.java).apply {
            action = ACTION
            data = Uri.Builder().scheme("dayflow").authority("reminder").appendPath(id).build()
            putExtra("at", at)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun cancel(context: Context, id: String) {
        context.getSystemService(AlarmManager::class.java).cancel(operation(context, id))
        context.getSystemService(NotificationManager::class.java).cancel(id, 0)
    }

    /** Serialized with delivery. Metadata contains IDs/timestamps, never task text. */
    fun sync(context: Context, force: Boolean = false): Map<String, Any> {
        ensureChannel(context)
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = preferences.getStringSet("ids", emptySet())!!.toSet()
        val snapshot = ReminderStore.read(context) // Fail without replacing registrations if the DB is busy/unreadable.
        val permitted = allowed(context)
        val tasks = if (snapshot.enabled && permitted) snapshot.tasks else emptyList()
        val current = tasks.map { it.id }.toSet()
        val editor = preferences.edit()
        for (id in previous - current) {
            cancel(context, id)
            editor.remove("at:$id").remove("fired:$id")
        }
        val now = System.currentTimeMillis()
        var future = 0
        for (task in tasks) {
            val oldAt = preferences.getLong("at:${task.id}", -1)
            val changed = oldAt != task.at
            if (changed) {
                cancel(context, task.id)
                editor.remove("fired:${task.id}")
            }
            if (task.at > now && preferences.getLong("fired:${task.id}", -1) != task.at) {
                future++
                if (force || changed || task.id !in previous) {
                    context.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP, task.at, operation(context, task.id, task.at)
                    )
                }
            }
            // An unchanged overdue alarm is allowed to arrive late. Newly added
            // past reminders are never replayed when opening the app or rebooting.
            editor.putLong("at:${task.id}", task.at)
        }
        check(editor.putStringSet("ids", current).commit()) { "Could not save reminder registrations" }
        return mapOf("allowed" to permitted, "enabled" to snapshot.enabled, "scheduled" to future)
    }

    @SuppressLint("MissingPermission") // allowed() checks runtime and channel permission immediately before delivery.
    fun deliver(context: Context, id: String, expectedAt: Long) {
        ensureChannel(context)
        val snapshot = ReminderStore.read(context)
        if (!snapshot.enabled || !allowed(context)) return
        val task = snapshot.tasks.firstOrNull { it.id == id && it.at == expectedAt } ?: return
        if (task.at > System.currentTimeMillis()) return
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (preferences.getLong("fired:$id", -1) == task.at) return
        val openApp = PendingIntent.getActivity(context, 0,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        val notification = builder.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(task.title).setContentText("Your DAYFLOW task reminder")
            .setCategory(Notification.CATEGORY_REMINDER).setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(openApp).setAutoCancel(true).setOnlyAlertOnce(true).build()
        context.getSystemService(NotificationManager::class.java).notify(task.id, 0, notification)
        preferences.edit().putLong("fired:$id", task.at).commit()
    }
}
