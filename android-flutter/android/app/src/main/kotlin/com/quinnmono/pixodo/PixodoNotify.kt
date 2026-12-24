package com.quinnmono.pixodo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Local notifications for PIXODO: task reminders (AlarmManager + broadcast receiver),
 * a persistent calm-session notification with a live countdown (chronometer),
 * and an end-of-calm alarm. No network, no push.
 */
object PixodoNotify {
    const val CH_REMIND = "pixodo_remind"
    const val CH_MED = "pixodo_med"
    const val CH_FOCUS = "pixodo_focus"
    const val MED_ID = 9001
    const val MED_END_ID = 9002
    const val FOCUS_ID = 9003

    /** Notification id for a task: Java String.hashCode() & 0x0fffffff — Dart's _notifId matches this. */
    fun notifId(taskId: String): Int = taskId.hashCode() and 0x0fffffff

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(
                NotificationChannel(CH_REMIND, "Task reminders", NotificationManager.IMPORTANCE_HIGH)
            )
            nm.createNotificationChannel(
                NotificationChannel(CH_MED, "Calm timer", NotificationManager.IMPORTANCE_LOW)
            )
            nm.createNotificationChannel(
                NotificationChannel(CH_FOCUS, "Focus timer", NotificationManager.IMPORTANCE_LOW)
            )
        }
    }

    private fun builder(ctx: Context, ch: String): Notification.Builder {
        return if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, ch)
        else @Suppress("DEPRECATION") Notification.Builder(ctx)
    }

    private fun openIntent(ctx: Context): PendingIntent? {
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return null
        launch.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx, 1, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** Ongoing notification whose chronometer counts DOWN to [endAt] (epoch ms). */
    fun showMed(ctx: Context, endAt: Long, title: String, text: String) {
        ensureChannels(ctx)
        val b = builder(ctx, CH_MED)
            .setSmallIcon(R.drawable.ic_stat_pixodo)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setWhen(endAt)
            .setUsesChronometer(true)
        if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
        openIntent(ctx)?.let { b.setContentIntent(it) }
        notify(ctx, MED_ID, b)
    }

    fun hideMed(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(MED_ID)
    }

    /** Ongoing focus notification whose chronometer counts DOWN to [endAt] (epoch ms). */
    fun showFocus(ctx: Context, endAt: Long, title: String, text: String) {
        ensureChannels(ctx)
        val b = builder(ctx, CH_FOCUS)
            .setSmallIcon(R.drawable.ic_stat_pixodo)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setWhen(endAt)
            .setUsesChronometer(true)
        if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
        openIntent(ctx)?.let { b.setContentIntent(it) }
        notify(ctx, FOCUS_ID, b)
    }

    fun hideFocus(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(FOCUS_ID)
    }

    /** Schedule an alarm notification at [at] (epoch ms) with a fixed notification id. */
    fun schedule(ctx: Context, id: Int, at: Long, title: String, text: String) {
        ensureChannels(ctx)
        val i = Intent(ctx, ReminderReceiver::class.java)
            .putExtra("id", id)
            .putExtra("title", title)
            .putExtra("text", text)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pi = PendingIntent.getBroadcast(ctx, id, i, flags)
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    fun cancel(ctx: Context, id: Int) {
        val i = Intent(ctx, ReminderReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            ctx, id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pi)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(id)
    }

    fun notifyNow(ctx: Context, id: Int, title: String, text: String) {
        ensureChannels(ctx)
        val b = builder(ctx, CH_REMIND)
            .setSmallIcon(R.drawable.ic_stat_pixodo)
            .setContentTitle(title)
            .setContentText(text)
            .setAutoCancel(true)
            .setPriority(Notification.PRIORITY_HIGH)
        openIntent(ctx)?.let { b.setContentIntent(it) }
        notify(ctx, id, b)
    }

    private fun notify(ctx: Context, id: Int, b: Notification.Builder) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(id, b.build())
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS not granted yet: ignore quietly
        }
    }
}