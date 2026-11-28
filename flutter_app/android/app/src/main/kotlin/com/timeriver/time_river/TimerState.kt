package com.timeriver.time_river

import android.content.SharedPreferences

// Accessed only on the Android main thread, by the channel and the receiver.
internal class TimerState(private val prefs: SharedPreferences) {
    val activeId: String? get() = prefs.getString("activeId", null)

    fun sync(id: String?): Boolean {
        if (id != null && prefs.contains("stop:$id")) return false
        val previous = activeId
        if (previous != id && !prefs.edit().putString("activeId", id).commit()) {
            prefs.edit().putString("activeId", previous).apply()
            error("Could not save active timer")
        }
        return true
    }

    fun stop(id: String, endedAt: Long): Map<String, Any>? {
        if (id != activeId) return null
        if (!prefs.edit().putLong("stop:$id", endedAt).remove("activeId").commit()) {
            // A failed commit still changes the in-memory preferences; keep Stop retryable.
            prefs.edit().remove("stop:$id").putString("activeId", id).apply()
            error("Could not save timer stop")
        }
        return stopResult(id, endedAt)
    }

    fun pendingStop(): Map<String, Any>? = prefs.all.entries
        .filter { it.key.startsWith("stop:") }
        .minByOrNull { it.value as Long }
        ?.let { stopResult(it.key.removePrefix("stop:"), it.value as Long) }

    fun ackStop(id: String): Boolean {
        val key = "stop:$id"
        if (!prefs.contains(key)) return false
        val endedAt = prefs.getLong(key, 0)
        if (!prefs.edit().remove(key).commit()) {
            prefs.edit().putLong(key, endedAt).apply()
            error("Could not acknowledge timer stop")
        }
        return true
    }

    private fun stopResult(id: String, endedAt: Long) = mapOf("id" to id, "endedAt" to endedAt)
}
