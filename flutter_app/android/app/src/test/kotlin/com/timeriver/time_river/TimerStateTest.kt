package com.timeriver.time_river

import android.content.SharedPreferences
import java.lang.reflect.Proxy
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TimerStateTest {
    @Test
    fun staleActionsAndSyncCannotStopOrReplaceAnotherTimer() {
        val prefs = MemoryPreferences()
        val state = TimerState(prefs.preferences)
        assertTrue(state.sync("first"))
        assertTrue(state.sync("second"))
        assertNull(state.stop("first", 100L))
        val stop = mapOf("id" to "second", "endedAt" to 200L)
        assertEquals(stop, state.stop("second", 200L))

        val reopened = TimerState(prefs.preferences)
        assertEquals(stop, reopened.pendingStop())
        assertNull(reopened.activeId)
        assertTrue(reopened.sync("third"))
        assertFalse(reopened.sync("second"))
        assertEquals("third", reopened.activeId)
        assertNull(reopened.stop("second", 300L))
        val nextStop = mapOf("id" to "third", "endedAt" to 400L)
        assertEquals(nextStop, reopened.stop("third", 400L))
        assertFalse(reopened.ackStop("first"))
        reopened.sync(null)
        assertEquals(stop, reopened.pendingStop())
        assertTrue(reopened.ackStop("second"))
        assertEquals(nextStop, reopened.pendingStop())
        assertTrue(reopened.ackStop("third"))
        assertNull(reopened.pendingStop())
    }

    @Test
    fun stopRemainsRetryableIfCommitFails() {
        val prefs = MemoryPreferences()
        val state = TimerState(prefs.preferences)
        state.sync("first")
        prefs.failCommit = true
        assertTrue(runCatching { state.stop("first", 100L) }.exceptionOrNull() is IllegalStateException)
        assertEquals("first", state.activeId)
        assertNull(state.pendingStop())
        prefs.failCommit = false
        assertNotNull(state.stop("first", 200L))
    }

    private class MemoryPreferences {
        private val values = mutableMapOf<String, Any?>()
        var failCommit = false
        val preferences = proxy<SharedPreferences> { _, name, args ->
            when (name) {
                "getAll" -> values.toMap()
                "getString", "getLong" -> values[args[0]] ?: args[1]
                "contains" -> values.containsKey(args[0])
                "edit" -> editor()
                else -> error(name)
            }
        }

        private fun editor(): SharedPreferences.Editor {
            val changes = mutableMapOf<String, Any?>()
            return proxy { editor, name, args ->
                when (name) {
                    "putString", "putLong", "remove" -> editor.also {
                        changes[args[0] as String] = args.getOrNull(1)
                    }
                    "commit", "apply" -> {
                        changes.forEach { (key, value) -> if (value == null) values.remove(key) else values[key] = value }
                        !failCommit
                    }
                    else -> error(name)
                }
            }
        }

        private inline fun <reified T> proxy(crossinline call: (Any, String, Array<out Any?>) -> Any?): T =
            Proxy.newProxyInstance(T::class.java.classLoader, arrayOf(T::class.java)) { proxy, method, args ->
                call(proxy, method.name, args ?: emptyArray())
            } as T
    }
}
