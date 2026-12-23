package com.softxware.regula

import android.app.Activity
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The data folder and the time in the background, for `lib/services/app_shell.dart`. */
object AppShell {
    private var leftAt: Long? = null

    /**
     * Called from `onStop`. `elapsedRealtime` counts deep sleep and cannot be set.
     * The first time counts until Dart has asked for it.
     */
    fun enteredBackground() {
        leftAt = leftAt ?: SystemClock.elapsedRealtime()
    }

    fun register(activity: Activity, messenger: BinaryMessenger) {
        // A new engine starts locked. A time from the one before means nothing.
        leftAt = null
        val folder = activity.applicationContext.filesDir
        MethodChannel(messenger, "regula/app_shell").setMethodCallHandler { call, result ->
            when (call.method) {
                "dataDirectory" -> result.success(folder.path)
                "takeBackgroundTime" -> {
                    result.success(leftAt?.let { SystemClock.elapsedRealtime() - it })
                    leftAt = null
                }
                else -> result.notImplemented()
            }
        }
    }
}
