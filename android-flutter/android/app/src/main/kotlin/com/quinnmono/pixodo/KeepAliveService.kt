package com.quinnmono.pixodo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder

/**
 * Low-priority foreground service: keeps PIXODO alive in the background so the
 * reminder alarms stay armed, and re-arms them on a 4 hour heartbeat.
 * The ongoing notification can be hidden by the user in Settings (IMPORTANCE_MIN).
 */
class KeepAliveService : Service() {
    companion object {
        const val CH = "pixodo_alive"
        const val ID = 9004
        const val HEARTBEAT_REQ = 9104
        const val HEARTBEAT_MS = 4L * 60 * 60 * 1000

        fun start(ctx: Context) {
            try {
                val i = Intent(ctx, KeepAliveService::class.java)
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
            } catch (_: Exception) {
            }
        }

        fun stop(ctx: Context) {
            try {
                ctx.stopService(Intent(ctx, KeepAliveService::class.java))
            } catch (_: Exception) {
            }
        }

        fun channel(ctx: Context) {
            if (Build.VERSION.SDK_INT >= 26) {
                val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.createNotificationChannel(
                    NotificationChannel(CH, "Background service", NotificationManager.IMPORTANCE_MIN)
                )
            }
        }

        /** Schedule (or re-schedule) the 4-hourly reminder re-arm. */
        fun scheduleHeartbeat(ctx: Context) {
            try {
                val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val i = Intent(ctx, HeartbeatReceiver::class.java)
                val pi = PendingIntent.getBroadcast(
                    ctx, HEARTBEAT_REQ, i,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                am.setInexactRepeating(
                    AlarmManager.RTC_WAKEUP,
                    System.currentTimeMillis() + HEARTBEAT_MS,
                    HEARTBEAT_MS,
                    pi
                )
            } catch (_: Exception) {
            }
        }

        fun cancelHeartbeat(ctx: Context) {
            try {
                val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val pi = PendingIntent.getBroadcast(
                    ctx, HEARTBEAT_REQ, Intent(ctx, HeartbeatReceiver::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                am.cancel(pi)
            } catch (_: Exception) {
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        channel(this)
        val zh = PixodoReplan.state(this)?.optString("lang", "en") == "zh"
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CH) else @Suppress("DEPRECATION") Notification.Builder(this)
        b.setSmallIcon(R.drawable.ic_stat_pixodo)
            .setContentTitle(if (zh) "PIXODO · 后台运行中" else "PIXODO · running in the background")
            .setContentText(if (zh) "提醒会准时到达" else "Task reminders arrive on time")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(Notification.PRIORITY_MIN)
        openIntent()?.let { b.setContentIntent(it) }
        startForeground(ID, b.build())
        scheduleHeartbeat(this)
        return START_STICKY
    }

    private fun openIntent(): PendingIntent? {
        val launch = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        launch.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            this, 2, launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    override fun onDestroy() {
        super.onDestroy()
    }
}
