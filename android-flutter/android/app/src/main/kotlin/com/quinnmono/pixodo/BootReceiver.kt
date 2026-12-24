package com.quinnmono.pixodo

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Boot / app-update: Android clears every AlarmManager alarm on reboot, so
 * PIXODO re-arms all task reminders from the saved state and, when enabled,
 * restarts the keep-alive foreground service.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val a = intent.action ?: return
        if (a != Intent.ACTION_BOOT_COMPLETED &&
            a != Intent.ACTION_MY_PACKAGE_REPLACED &&
            a != "android.intent.action.QUICKBOOT_POWERON"
        ) return
        PixodoNotify.ensureChannels(context)
        if (PixodoReplan.keepAliveWanted(context)) KeepAliveService.start(context)
        PixodoReplan.rescheduleAll(context)
    }
}
