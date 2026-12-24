package com.quinnmono.pixodo

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.content.Intent
import android.os.Build
import android.media.SoundPool
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts the Flutter view and a tiny native sound channel for the 8-bit SFX.
 * Dart calls MethodChannel("pixodo/audio").invokeMethod("play", {"name": "done"}).
 * The WAV files live in the Flutter asset bundle under assets/sounds; they are
 * copied to cacheDir once and preloaded into a SoundPool so playback is instant.
 */
class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null
    private val soundIds = HashMap<String, Int>()
    private val pending = HashMap<Int, String>()
    private val soundNames = listOf("done", "coin", "calm", "buy", "drop", "start")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val sp = SoundPool.Builder().setMaxStreams(4).setAudioAttributes(attrs).build()
        sp.setOnLoadCompleteListener { _, sampleId, status ->
            if (status == 0) {
                val name = pending.remove(sampleId)
                if (name != null) soundIds[name] = sampleId
            }
        }
        pool = sp

        val dir = File(cacheDir, "sfx")
        if (!dir.exists()) dir.mkdirs()
        for (name in soundNames) {
            try {
                val dst = File(dir, "$name.wav")
                assets.open("flutter_assets/assets/sounds/$name.wav").use { input ->
                    dst.outputStream().use { out -> input.copyTo(out) }
                }
                val id = sp.load(dst.absolutePath, 1)
                pending[id] = name
            } catch (_: Exception) {
                // a missing sound must never break the app
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pixodo/audio")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val name = call.argument<String>("name") ?: ""
                    val id = soundIds[name]
                    if (id != null) {
                        sp.play(id, 1f, 1f, 1, 0, 1f)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
        PixodoNotify.ensureChannels(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pixodo/notify")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7001)
                        }
                        result.success(true)
                    }
                    "notify" -> {
                        val id = call.argument<Int>("id") ?: 1
                        val title = call.argument<String>("title") ?: "PIXODO"
                        val text = call.argument<String>("text") ?: ""
                        PixodoNotify.notifyNow(applicationContext, id, title, text)
                        result.success(true)
                    }
                    "schedule" -> {
                        val id = call.argument<Int>("id") ?: 1
                        val at = (call.argument<Number>("at") ?: 0).toLong()
                        val title = call.argument<String>("title") ?: "PIXODO"
                        val text = call.argument<String>("text") ?: ""
                        PixodoNotify.schedule(applicationContext, id, at, title, text)
                        result.success(true)
                    }
                    "cancel" -> {
                        val id = call.argument<Int>("id") ?: 1
                        PixodoNotify.cancel(applicationContext, id)
                        result.success(true)
                    }
                    "showMed" -> {
                        val endAt = (call.argument<Number>("endAt") ?: 0).toLong()
                        val title = call.argument<String>("title") ?: "PIXODO"
                        val text = call.argument<String>("text") ?: ""
                        PixodoNotify.showMed(applicationContext, endAt, title, text)
                        result.success(true)
                    }
                    "hideMed" -> {
                        PixodoNotify.hideMed(applicationContext)
                        result.success(true)
                    }
                    "showFocus" -> {
                        val endAt = (call.argument<Number>("endAt") ?: 0).toLong()
                        val title = call.argument<String>("title") ?: "PIXODO"
                        val text = call.argument<String>("text") ?: ""
                        PixodoNotify.showFocus(applicationContext, endAt, title, text)
                        result.success(true)
                    }
                    "hideFocus" -> {
                        PixodoNotify.hideFocus(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pixodo/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAlive" -> {
                        val on = call.argument<Boolean>("on") ?: true
                        if (on) KeepAliveService.start(applicationContext) else KeepAliveService.stop(applicationContext)
                        result.success(true)
                    }
                    "status" -> {
                        val am = getSystemService(ALARM_SERVICE) as android.app.AlarmManager
                        val exact = if (Build.VERSION.SDK_INT >= 31) am.canScheduleExactAlarms() else true
                        val pm = getSystemService(PowerManager::class.java)
                        val battery = if (Build.VERSION.SDK_INT >= 23) pm.isIgnoringBatteryOptimizations(packageName) else true
                        result.success(mapOf("exactAlarm" to exact, "batteryExempt" to battery))
                    }
                    "batteryExempt" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 23) {
                                val pm = getSystemService(PowerManager::class.java)
                                if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                                    val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    startActivity(i)
                                }
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "exactAlarm" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 31) {
                                val i = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
                                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(i)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "appSettings" -> {
                        try {
                            val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "lockTask" -> {
                        try {
                            startLockTask()
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "unlockTask" -> {
                        try {
                            stopLockTask()
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        super.onDestroy()
    }
}