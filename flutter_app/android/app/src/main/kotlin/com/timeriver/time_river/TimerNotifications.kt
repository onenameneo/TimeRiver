package com.timeriver.time_river

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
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
    val started: String? = null,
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
                optional("running"), optional("stop"), optional("started"),
            )
        }
    }
}

internal data class NotificationCopy(
    val title: String,
    val text: String,
    val subText: String?,
)

internal object TimerNotifications {
    internal const val LEGACY_CHANNEL = "timer"
    internal const val LIVE_CHANNEL = "timer_live"
    internal const val EXTRA_REQUEST_PROMOTED_ONGOING = "android.requestPromotedOngoing"
    private const val NOTIFICATION_ID = 1
    const val STOP_SCHEME = "timeriver-stop"
    var onStop: ((Map<String, Any>) -> Unit)? = null

    fun state(context: Context) = TimerState(context.getSharedPreferences("timer", Context.MODE_PRIVATE))

    fun dismiss(context: Context) = context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)

    internal fun isLiveUpdatesSupported(sdkInt: Int = Build.VERSION.SDK_INT): Boolean =
        sdkInt >= Build.VERSION_CODES.BAKLAVA

    internal fun channelIdFor(sdkInt: Int = Build.VERSION.SDK_INT): String =
        if (isLiveUpdatesSupported(sdkInt)) LIVE_CHANNEL else LEGACY_CHANNEL

    internal fun resolveCopy(timer: RunningTimer, fallbackRunning: String): NotificationCopy {
        val runningLabel = timer.running?.trim()?.ifEmpty { null } ?: fallbackRunning
        val baseTitle = timer.title.trim().ifEmpty { runningLabel }
        // SF Symbol names aren't renderable here; use the stopwatch icon for those.
        val symbol = timer.symbol.takeIf { it.any { char -> char.code > 127 } }
        val title = if (symbol == null) baseTitle else "$symbol $baseTitle"
        val goal = timer.goal?.trim()?.ifEmpty { null }
        val started = timer.started?.trim()?.ifEmpty { null }
        return if (goal != null) {
            NotificationCopy(title = title, text = goal, subText = started)
        } else {
            NotificationCopy(title = title, text = started ?: runningLabel, subText = null)
        }
    }

    fun liveUpdatesStatus(context: Context): Map<String, Any> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA) {
            return mapOf("supported" to false, "enabled" to false)
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        return mapOf(
            "supported" to true,
            "enabled" to (manager.areNotificationsEnabled() && manager.canPostPromotedNotifications()),
        )
    }

    fun openLiveUpdatesSettings(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        val primary = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA && manager.areNotificationsEnabled()) {
            Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            null
        }
        val fallback = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", context.packageName, null),
            )
        }
        for (intent in listOfNotNull(primary, fallback)) {
            if (context !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                context.startActivity(intent)
                return true
            } catch (_: ActivityNotFoundException) {
                // Fall back to the general app notification settings screen.
            }
        }
        return false
    }

    @Suppress("DEPRECATION")
    fun show(context: Context, timer: RunningTimer) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ensureChannel(context, manager))
        } else {
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }

        // PendingIntent identity ignores extras, so include the timer ID in its URI.
        val stop = Intent(context, TimerStopReceiver::class.java)
            .setData(Uri.fromParts(STOP_SCHEME, timer.id, null))
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val copy = resolveCopy(timer, context.getString(R.string.timer_running))
        builder
            .setSmallIcon(R.drawable.ic_timer)
            .setContentTitle(copy.title)
            .setContentText(copy.text)
            .setSubText(copy.subText)
            .setColor(accentColor(timer.color))
            .setWhen(timer.startedAt)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
            .addAction(Notification.Action.Builder(
                null,
                timer.stop ?: context.getString(R.string.timer_stop),
                PendingIntent.getBroadcast(context, 0, stop, PendingIntent.FLAG_IMMUTABLE),
            ).build())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder.setChronometerCountDown(false)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            // Leave shortCriticalText unset so Android 16 renders the live elapsed chronometer in the status bar chip.
            builder.addExtras(Bundle().apply {
                putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true)
            })
        }
        val notification = builder.build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA && !notification.hasPromotableCharacteristics()) {
            Log.w("TimerNotifications", "Timer notification did not meet Live Update promotable characteristics")
        }
        try {
            manager.notify(NOTIFICATION_ID, notification)
        } catch (e: SecurityException) {
            Log.w("TimerNotifications", "Could not post timer notification", e)
        }
    }

    private fun ensureChannel(context: Context, manager: NotificationManager): String {
        val channelId = channelIdFor()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            val channel = NotificationChannel(
                channelId,
                context.getString(R.string.timer_channel),
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
            manager.deleteNotificationChannel(LEGACY_CHANNEL)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(channelId, context.getString(R.string.timer_channel), NotificationManager.IMPORTANCE_LOW),
            )
        }
        return channelId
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
