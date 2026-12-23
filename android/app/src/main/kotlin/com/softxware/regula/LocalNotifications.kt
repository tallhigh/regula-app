package com.softxware.regula

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.GregorianCalendar
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Local notifications for `lib/services/notifications`.
 *
 * The plan is a file in `noBackupFilesDir`: fixed sentences and local times that
 * are still to come, nothing else. A reminder that must not come is simply not in
 * it. Each time has its own inexact alarm, so no alarm permission is needed.
 *
 * Runs on the main thread only. Errors carry a code only.
 */
object LocalNotifications {
    private const val CHANNEL = "reminders"
    private const val PERMISSION_REQUEST = 7

    /** The position decides the alarm numbers and the notification number. */
    private val KINDS = listOf("daily", "subscription")

    /** Alarm numbers per kind, more than are ever planned. */
    private const val ALARMS = 32

    /** A phone that was off or asleep still shows a reminder that is this late. */
    private const val MAX_DELAY_MS = 3 * 60 * 60 * 1000L

    /** Everyone who waits for the answer to the open permission question. */
    private val asked = mutableListOf<MethodChannel.Result>()

    fun register(activity: Activity, messenger: BinaryMessenger) {
        release()
        MethodChannel(messenger, "regula/notifications").setMethodCallHandler { call, result ->
            try {
                handle(activity, call, result)
            } catch (_: Exception) {
                result.error("notifications", null, null)
            }
        }
    }

    private fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "access" -> result.success(access(activity))
            "requestAccess" -> requestAccess(activity, result)
            "planned" -> result.success(moments(read(activity), call.arguments as String))
            "plan" -> {
                plan(activity, call)
                result.success(null)
            }
            "clear" -> {
                clear(activity)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // Permission.

    private fun access(context: Context): String {
        // Whether the system would still ask is only known after asking.
        if (Build.VERSION.SDK_INT >= 33 && !isPermitted(context)) return "askable"
        val manager = context.getSystemService(NotificationManager::class.java)
        val channelOff = Build.VERSION.SDK_INT >= 26 &&
            manager.getNotificationChannel(CHANNEL)?.importance ==
            NotificationManager.IMPORTANCE_NONE
        return if (channelOff || !manager.areNotificationsEnabled()) "switchedOff" else "granted"
    }

    private fun isPermitted(context: Context) = Build.VERSION.SDK_INT < 33 ||
        context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
        PackageManager.PERMISSION_GRANTED

    private fun requestAccess(activity: Activity, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || isPermitted(activity)) {
            result.success(access(activity))
            return
        }
        asked += result
        // The system shows one question at a time and drops a second one.
        if (asked.size > 1) return
        try {
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                PERMISSION_REQUEST,
            )
        } catch (_: Exception) {
            release()
        }
    }

    /**
     * The activity goes away with its Flutter engine, the answer would reach the next
     * one. That one reads the permission when it starts.
     */
    fun release() = answer("askable")

    private fun answer(access: String) {
        val waiting = asked.toList()
        asked.clear()
        waiting.forEach { it.success(access) }
    }

    /** Called by the activity with every answer to a permission question. */
    fun onPermissionAnswer(activity: Activity, requestCode: Int, grants: IntArray) {
        if (requestCode != PERMISSION_REQUEST || Build.VERSION.SDK_INT < 33) return
        answer(when {
            isPermitted(activity) -> access(activity)
            // Interrupted, the user has not answered.
            grants.isEmpty() -> "askable"
            activity.shouldShowRequestPermissionRationale(
                Manifest.permission.POST_NOTIFICATIONS,
            ) -> "askable"
            else -> "refused"
        })
    }

    // The plan.

    private fun file(context: Context) = AtomicFile(File(context.noBackupFilesDir, "reminders"))

    /** Empty if there is none or it cannot be read. */
    private fun read(context: Context): JSONObject {
        val file = file(context)
        if (!file.baseFile.exists()) return JSONObject()
        return try {
            JSONObject(String(file.readFully()))
        } catch (_: JSONException) {
            JSONObject()
        }
    }

    private fun write(context: Context, plan: JSONObject) {
        val file = file(context)
        if (KINDS.all { moments(plan, it).isEmpty() }) {
            file.delete()
            return
        }
        val stream = file.startWrite()
        try {
            stream.write(plan.toString().toByteArray())
            file.finishWrite(stream)
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
    }

    private fun moments(plan: JSONObject, kind: String): List<String> {
        val list = plan.optJSONObject(kind)?.optJSONArray("moments") ?: return emptyList()
        return List(list.length()) { list.getString(it) }
    }

    private fun plan(context: Context, call: MethodCall) {
        val plan = read(context)
        val before = KINDS.map { moments(plan, it) }
        plan.put("title", call.argument<String>("title"))
        plan.put("channel", call.argument<String>("channel"))
        put(plan, call.argument("kind")!!, call.argument("body")!!, call.argument("moments")!!)
        write(context, plan)
        arm(context, plan, before)
    }

    private fun put(plan: JSONObject, kind: String, body: String, moments: List<String>) {
        plan.put(kind, JSONObject().put("body", body).put("moments", JSONArray(moments)))
    }

    private fun clear(context: Context) {
        val file = file(context)
        file.delete()
        arm(context, JSONObject())
        context.getSystemService(NotificationManager::class.java).cancelAll()
        check(!file.baseFile.exists())
    }

    /**
     * Sets the alarms of [plan] and cancels all others. An alarm may be due and come
     * only later, it is inexact. If it was set for the same time [before], it is left
     * alone.
     */
    private fun arm(context: Context, plan: JSONObject, before: List<List<String>>? = null) {
        val now = System.currentTimeMillis()
        val alarms = context.getSystemService(AlarmManager::class.java)
        KINDS.forEachIndexed { index, kind ->
            val moments = moments(plan, kind)
            for (number in 0 until ALARMS) {
                val code = index * ALARMS + number
                val moment = moments.getOrNull(number)
                if (moment == null) {
                    alarm(context, code, PendingIntent.FLAG_NO_CREATE)?.let {
                        alarms.cancel(it)
                        it.cancel()
                    }
                } else {
                    val isLate = instant(moment) <= now &&
                        before?.get(index)?.getOrNull(number) == moment
                    if (isLate && alarm(context, code, PendingIntent.FLAG_NO_CREATE) != null) {
                        continue
                    }
                    alarms.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        instant(moment),
                        alarm(context, code, PendingIntent.FLAG_UPDATE_CURRENT)!!,
                    )
                }
            }
        }
    }

    /** The intent says nothing, the receiver looks at the plan. */
    private fun alarm(context: Context, code: Int, flag: Int): PendingIntent? =
        PendingIntent.getBroadcast(
            context,
            code,
            Intent(context, ReminderReceiver::class.java),
            flag or PendingIntent.FLAG_IMMUTABLE,
        )

    /**
     * In the time zone the phone is in now. A time that a clock change skips comes
     * one hour later, of a time that comes twice the second one counts.
     */
    private fun instant(moment: String): Long {
        val (year, month, day, hour, minute) = moment.split('-', 'T', ':').map(String::toInt)
        return GregorianCalendar(year, month - 1, day, hour, minute).timeInMillis
    }

    /**
     * Shows what is due, forgets it and sets the alarms again. For an alarm and for
     * everything that loses or moves alarms: a restart, an update, a new time or
     * time zone.
     */
    fun update(context: Context) {
        val plan = read(context)
        val now = System.currentTimeMillis()
        for (kind in KINDS) {
            val (due, later) = moments(plan, kind).partition { instant(it) <= now }
            if (due.isEmpty()) continue
            val body = plan.getJSONObject(kind).getString("body")
            put(plan, kind, body, later)
            if (due.any { now - instant(it) <= MAX_DELAY_MS }) show(context, plan, kind, body)
        }
        write(context, plan)
        arm(context, plan)
    }

    private fun show(context: Context, plan: JSONObject, kind: String, body: String) {
        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    plan.getString("channel"),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setDefaults(Notification.DEFAULT_SOUND)
        }
        // Like a tap on the app icon: no screen, no data.
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        val tap = PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE)
        manager.notify(
            KINDS.indexOf(kind),
            builder
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(plan.getString("title"))
                .setContentText(body)
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build(),
        )
    }
}

/** Starts no Flutter engine and opens no diary: the phone may be locked. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            LocalNotifications.update(context)
        } catch (_: Exception) {
            // The next start of the app plans everything again.
        }
    }
}
