package com.timeriver.time_river

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val timerState by lazy { TimerNotifications.state(this) }
    private var timerChannel: MethodChannel? = null
    private var timerAwaitingPermission: RunningTimer? = null
    private val notifyStopped: (Map<String, Any>) -> Unit = { timerChannel?.invokeMethod("timerStopped", it) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        timerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timeriver/timer").also { channel ->
            channel.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "sync" -> {
                            syncTimer(call.arguments?.let(RunningTimer::parse))
                            result.success(null)
                        }
                        "pendingStop" -> result.success(timerState.pendingStop())
                        "ackStop" -> {
                            val id = call.arguments as? String ?: throw IllegalArgumentException("Expected timer id")
                            if (timerState.ackStop(id)) timerState.pendingStop()?.let(notifyStopped)
                            result.success(null)
                        }
                        "liveUpdatesStatus" -> result.success(TimerNotifications.liveUpdatesStatus(this))
                        "openLiveUpdatesSettings" -> result.success(TimerNotifications.openLiveUpdatesSettings(this))
                        else -> result.notImplemented()
                    }
                } catch (e: IllegalArgumentException) {
                    result.error("invalid_arguments", e.message, null)
                } catch (e: IllegalStateException) {
                    result.error("timer_state", e.message, null)
                }
            }
        }
        TimerNotifications.onStop = notifyStopped
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (TimerNotifications.onStop === notifyStopped) TimerNotifications.onStop = null
        timerChannel?.setMethodCallHandler(null)
        timerChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun syncTimer(timer: RunningTimer?) {
        if (!timerState.sync(timer?.id)) {
            if (timerState.activeId == null) TimerNotifications.dismiss(this)
            return
        }
        timerAwaitingPermission = null
        if (timer == null) {
            TimerNotifications.dismiss(this)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            timerAwaitingPermission = timer
            val prefs = getPreferences(MODE_PRIVATE)
            if (!prefs.getBoolean("askedForTimerNotifications", false)) {
                prefs.edit().putBoolean("askedForTimerNotifications", true).apply()
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), TIMER_PERMISSION_REQUEST)
            }
        } else {
            TimerNotifications.show(this, timer)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != TIMER_PERMISSION_REQUEST) return
        val timer = timerAwaitingPermission
        timerAwaitingPermission = null
        if (timer != null && timerState.activeId == timer.id && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            TimerNotifications.show(this, timer)
        }
    }

    private companion object {
        const val TIMER_PERMISSION_REQUEST = 3107
    }
}
