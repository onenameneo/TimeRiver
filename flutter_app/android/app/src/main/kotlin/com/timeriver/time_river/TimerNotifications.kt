package com.timeriver.time_river

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.util.Log
import java.util.UUID

internal data class RunningTimer(
    val id: String,
    val title: String,
    val symbol: String,
    val color: String,
    val startedAt: Long,
    val goal: String?,
    val running: String?,
    val stop: String?,
) {
    companion object {
        fun parse(arguments: Any): RunningTimer {
            val fields = arguments as? Map<*, *> ?: throw IllegalArgumentException("Expected a timer map")
            val id = fields["id"] as? String ?: throw IllegalArgumentException("Expected timer id")
            require(UUID.fromString(id).toString().equals(id, ignoreCase = true)) { "Expected a UUID" }
            val startedAt = when (val value = fields["startedAt"]) {
                is Long -> value
                is Int -> value.toLong()
                else -> throw IllegalArgumentException("Expected epoch milliseconds for startedAt")
            }
            val goal = fields["goal"]
            require(goal == null || goal is String) { "Expected goal to be a string or null" }
            fun text(key: String) = fields[key] as? String
                ?: throw IllegalArgumentException("Expected $key to be a string")
            fun optional(key: String): String? {
                val value = fields[key] ?: return null
                require(value is String) { "Expected $key to be a string or null" }
                return value
            }
            return RunningTimer(
                id, text("title"), text("symbol"), text("color"), startedAt, goal as String?,
                optional("running"), optional("stop"),
            )
        }
    }
}

internal object TimerNotifications {
    private const val CHANNEL = "timer"
    private const val NOTIFICATION_ID = 1
    const val STOP_SCHEME = "timeriver-stop"
    var onStop: ((Map<String, Any>) -> Unit)? = null

    fun state(context: Context) = TimerState(context.getSharedPreferences("timer", Context.MODE_PRIVATE))

    fun dismiss(context: Context) = context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)

    @Suppress("DEPRECATION")
    fun show(context: Context, timer: RunningTimer) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.timer_channel), NotificationManager.IMPORTANCE_LOW),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }

        // PendingIntent identity ignores extras, so include the timer ID in its URI.
        val stop = Intent(context, TimerStopReceiver::class.java)
            .setData(Uri.fromParts(STOP_SCHEME, timer.id, null))
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val title = timer.title.ifBlank {
            timer.running ?: context.getString(R.string.timer_running)
        }
        // SF Symbol names aren't renderable here; use the stopwatch icon for those.
        val symbol = timer.symbol.takeIf { it.any { char -> char.code > 127 } }
        val notification = builder
            .setSmallIcon(R.drawable.ic_timer)
            .setContentTitle(if (symbol == null) title else "$symbol $title")
            .setContentText(timer.goal)
            .setColor(accentColor(timer.color))
            .setWhen(timer.startedAt)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
            .addAction(Notification.Action.Builder(
                null,
                timer.stop ?: context.getString(R.string.timer_stop),
                PendingIntent.getBroadcast(context, 0, stop, PendingIntent.FLAG_IMMUTABLE),
            ).build())
            .build()
        try {
            manager.notify(NOTIFICATION_ID, notification)
        } catch (e: SecurityException) {
            Log.w("TimerNotifications", "Could not post timer notification", e)
        }
    }

    private fun accentColor(color: String): Int {
        val rgb = when (color) {
            "blue" -> 0x2166AD
            "purple" -> 0x7951B0
            "peach" -> 0xA0521D
            "mint" -> 0x087568
            "pink" -> 0xAD416A
            "green" -> 0x457322
            "indigo" -> 0x4F59B8
            "red" -> 0xB33E43
            "amber" -> 0x8B6010
            "teal" -> 0x0B7184
            else -> return runCatching { Color.parseColor(color) }.getOrDefault(Color.TRANSPARENT)
        }
        return rgb or 0xFF000000.toInt()
    }
}

class TimerStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.takeIf { it.scheme == TimerNotifications.STOP_SCHEME }?.schemeSpecificPart ?: return
        val stop = try {
            TimerNotifications.state(context).stop(id, System.currentTimeMillis())
        } catch (e: IllegalStateException) {
            Log.e("TimerNotifications", "Could not record timer stop", e)
            return
        } ?: return
        TimerNotifications.dismiss(context)
        TimerNotifications.onStop?.invoke(stop)
    }
}
