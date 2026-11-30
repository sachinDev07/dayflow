package com.dayflow.dayflow.notifications

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ReminderScheduler.ACTION) return
        val id = intent.data?.lastPathSegment ?: return
        val expectedAt = intent.getLongExtra("at", -1)
        val pending = goAsync()
        ReminderScheduler.executor.execute {
            try {
                ReminderScheduler.deliver(context.applicationContext, id, expectedAt)
            } catch (_: Exception) {
                // Never expose task text in platform logs or notify from stale data.
                Log.w("DayflowReminders", "Reminder could not be verified; notification suppressed")
            } finally { pending.finish() }
        }
    }
}

class ReminderRescheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action !in setOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED)) return
        val pending = goAsync()
        ReminderScheduler.executor.execute {
            try {
                ReminderScheduler.sync(context.applicationContext, force = true)
            } catch (_: Exception) {
                Log.w("DayflowReminders", "Reminder refresh deferred until DAYFLOW reopens")
            } finally { pending.finish() }
        }
    }
}
