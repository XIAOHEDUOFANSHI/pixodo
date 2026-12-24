package com.quinnmono.pixodo

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Fired by AlarmManager: posts a task reminder or the calm-end notification. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1)
        val title = intent.getStringExtra("title") ?: "PIXODO"
        val text = intent.getStringExtra("text") ?: ""
        PixodoNotify.notifyNow(context, id, title, text)
    }
}
