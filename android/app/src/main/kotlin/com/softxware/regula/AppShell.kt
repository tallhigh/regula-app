package com.softxware.regula

import android.app.Activity
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The data folder and the time in the background, for `lib/services/app_shell.dart`. */
object AppShell {
    private var leftAt: Long? = null

    /** Called from `onStop`. `elapsedRealtime` counts deep sleep and cannot be set. */
    fun enteredBackground() {
        leftAt = SystemClock.elapsedRealtime()
    }

    fun register(activity: Activity, messenger: BinaryMessenger) {
        val folder = activity.applicationContext.filesDir
        MethodChannel(messenger, "regula/app_shell").setMethodCallHandler { call, result ->
            when (call.method) {
                "dataDirectory" -> result.success(folder.path)
                "timeSinceBackground" ->
                    result.success(leftAt?.let { SystemClock.elapsedRealtime() - it })
                else -> result.notImplemented()
            }
        }
    }
}
