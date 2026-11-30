package com.dayflow.dayflow.notifications

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import java.io.File

data class ReminderTask(val id: String, val title: String, val at: Long)
data class ReminderSnapshot(val enabled: Boolean, val tasks: List<ReminderTask>)

/** Drift owns this schema. Native readers never create, migrate or write it. */
object ReminderStore {
    fun read(context: Context): ReminderSnapshot {
        val file = File(context.filesDir, "dayflow.sqlite")
        if (!file.exists()) return ReminderSnapshot(false, emptyList())
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            check(db.version == 1) { "Unsupported DAYFLOW schema" }
            val enabled = db.rawQuery("SELECT reminders_enabled FROM app_settings WHERE id = 1", null).use {
                check(it.moveToFirst()) { "Settings are unavailable" }
                it.getInt(0) != 0
            }
            if (!enabled) return ReminderSnapshot(false, emptyList())
            val tasks = mutableListOf<ReminderTask>()
            db.rawQuery("SELECT id, title, reminder_at FROM tasks WHERE deleted_at IS NULL AND is_completed = 0 AND reminder_at IS NOT NULL", null).use {
                while (it.moveToNext()) tasks.add(ReminderTask(it.getString(0), it.getString(1), it.getLong(2)))
            }
            return ReminderSnapshot(true, tasks)
        }
    }
}
