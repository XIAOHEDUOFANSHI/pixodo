package com.quinnmono.pixodo

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Fired by the keep-alive heartbeat: re-arm reminders from the saved state (safety net). */
class HeartbeatReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        PixodoReplan.rescheduleAll(context)
        KeepAliveService.scheduleHeartbeat(context)
    }
}
