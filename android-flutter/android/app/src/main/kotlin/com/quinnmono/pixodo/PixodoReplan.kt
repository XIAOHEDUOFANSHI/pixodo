package com.quinnmono.pixodo

import android.content.Context
import org.json.JSONObject
import java.util.Calendar

/**
 * Re-arms reminder alarms from the state Flutter saved in SharedPreferences.
 * Used after a reboot, after the app is updated, and by the keep-alive heartbeat.
 *
 * State lives in `FlutterSharedPreferences` under `flutter.pixodo.state` as JSON
 * (same shape the Rust core produces): tasks[] {id, title, at "HH:MM", due "YYYY-MM-DD", done}.
 */
object PixodoReplan {
    private const val PREFS = "FlutterSharedPreferences"
    private const val KEY_STATE = "flutter.pixodo.state"

    fun state(ctx: Context): JSONObject? {
        val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = sp.getString(KEY_STATE, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    /** Whether the user wants the keep-alive foreground service (default on). */
    fun keepAliveWanted(ctx: Context): Boolean = state(ctx)?.optBoolean("keepAlive", true) ?: true

    /**
     * Epoch ms of the next reminder for a task, or null when there is none or it is in the past.
     *  - due set: that date + `at` (09:00 when `at` is empty)
     *  - no due, only `at`: the next occurrence (today if still ahead, else tomorrow)
     */
    fun reminderAt(due: String, at: String, now: Long): Long? {
        if (at.isEmpty() && due.isEmpty()) return null
        val hm = if (at.isNotEmpty()) {
            val p = at.split(":")
            if (p.size != 2) return null
            val hh = p[0].toIntOrNull() ?: return null
            val mm = p[1].toIntOrNull() ?: return null
            if (hh !in 0..23 || mm !in 0..59) return null
            hh to mm
        } else {
            9 to 0
        }

        val cal = Calendar.getInstance()
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)

        if (due.isNotEmpty()) {
            val p = due.split("-")
            if (p.size != 3) return null
            val y = p[0].toIntOrNull() ?: return null
            val m = p[1].toIntOrNull() ?: return null
            val d = p[2].toIntOrNull() ?: return null
            cal.set(y, m - 1, d, hm.first, hm.second)
            val t = cal.timeInMillis
            return if (t > now) t else null
        }

        cal.set(Calendar.HOUR_OF_DAY, hm.first)
        cal.set(Calendar.MINUTE, hm.second)
        var t = cal.timeInMillis
        if (t <= now) t += 24L * 60 * 60 * 1000
        return t
    }

    /** Schedule (or silently drop) every pending task reminder in the saved state. */
    fun rescheduleAll(ctx: Context) {
        val root = state(ctx) ?: return
        val tasks = root.optJSONArray("tasks") ?: return
        val zh = root.optString("lang", "en") == "zh"
        val now = System.currentTimeMillis()
        for (i in 0 until tasks.length()) {
            val t = tasks.optJSONObject(i) ?: continue
            if (t.optBoolean("done", false)) continue
            val id = t.optString("id", "")
            if (id.isEmpty()) continue
            val at = t.optString("at", "")
            val due = t.optString("due", "")
            val whenMs = reminderAt(due, at, now) ?: continue
            val title = if (zh) "PIXODO · 任务提醒" else "PIXODO · task reminder"
            val text = t.optString("title", "")
            PixodoNotify.schedule(ctx, PixodoNotify.notifId(id), whenMs, title, text)
        }
    }
}