package com.softxware.regula

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import kotlin.concurrent.thread

/**
 * "Save as" and the file picker for `lib/services/file_exchange.dart`. The rules are
 * in `docs/backup-screens.md`.
 *
 * The bytes go straight to the place the user chose. There is no temporary file, no
 * file provider and no permission, and access to a chosen file is not kept.
 *
 * Runs on the main thread, only files are read and written elsewhere. Errors carry a
 * code only: a system message can hold the name of the file.
 */
object FileExchange {
    /** Request codes from here on. Even ones save, odd ones pick. */
    private const val FIRST_CODE = 1000

    private class Transfer(
        val activity: Activity,
        val code: Int,
        val result: MethodChannel.Result,
        val bytes: ByteArray?,
        val maxBytes: Int,
    ) {
        /** [save] has the bytes and clears them. */
        var isSaving = false
    }

    /** The open call. Whatever comes back for another one is dropped. */
    @Volatile
    private var open: Transfer? = null
    private var calls = 0
    private val main = Handler(Looper.getMainLooper())

    fun register(activity: Activity, messenger: BinaryMessenger) {
        close()
        MethodChannel(messenger, "regula/files").setMethodCallHandler { call, result ->
            when (call.method) {
                "handOver" -> {
                    val name = call.argument<String>("name")!!
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                        // With another type the system may add an ending of its own.
                        .setType(
                            if (name.endsWith(".csv")) "text/csv" else "application/octet-stream",
                        )
                        .putExtra(Intent.EXTRA_TITLE, name)
                    begin(activity, intent, result, bytes = call.argument<ByteArray>("bytes")!!)
                }
                // Any file: the ending of a backup has no type that providers know.
                "pick" -> begin(
                    activity,
                    Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"),
                    result,
                    maxBytes = call.arguments as Int,
                )
                "close" -> {
                    close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun begin(
        activity: Activity,
        intent: Intent,
        result: MethodChannel.Result,
        bytes: ByteArray? = null,
        maxBytes: Int = 0,
    ) {
        close()
        // Not in front, or something lies above the app.
        if (!activity.hasWindowFocus()) {
            bytes?.fill(0)
            result.error("files", null, null)
            return
        }
        val code = FIRST_CODE + 2 * calls++ + if (bytes == null) 1 else 0
        val transfer = Transfer(activity, code, result, bytes, maxBytes)
        open = transfer
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), code)
        } catch (_: Exception) {
            // A phone without the system file screen.
            end(transfer, null)
        }
    }

    /** The diary was closed or the activity goes away with its Flutter engine. */
    fun close() {
        val transfer = open ?: return
        end(transfer, "cancelled")
        transfer.activity.finishActivity(transfer.code)
    }

    /** Clears the copy and answers, once. Null means that it failed. */
    private fun end(transfer: Transfer, answer: Any?) {
        if (open !== transfer) return
        open = null
        if (!transfer.isSaving) transfer.bytes?.fill(0)
        if (answer != null) {
            try {
                transfer.result.success(answer)
                return
            } catch (_: OutOfMemoryError) {
                // The channel copies a chosen file several times. Nothing was sent yet.
            }
        }
        transfer.result.error("files", null, null)
    }

    /** Called by the activity with every answer. False if it belongs to somebody else. */
    fun onAnswer(activity: Activity, code: Int, resultCode: Int, data: Intent?): Boolean {
        if (code < FIRST_CODE) return false
        val files = activity.applicationContext.contentResolver
        val uri = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        val transfer = open?.takeIf { it.code == code }
        when {
            transfer == null -> {
                // Locked meanwhile, or the system has stopped the app. The file that was
                // to be saved is there already, and empty.
                if (uri != null && code % 2 == 0) thread { deleteIfEmpty(files, uri) }
            }
            uri == null -> end(transfer, "cancelled")
            transfer.bytes != null -> {
                transfer.isSaving = true
                thread { save(files, uri, transfer, transfer.bytes) }
            }
            else -> thread {
                val answer = try {
                    read(files, uri, transfer)
                } catch (_: Exception) {
                    null
                } catch (_: OutOfMemoryError) {
                    null
                }
                main.post { end(transfer, answer) }
            }
        }
        return true
    }

    /**
     * A file that is complete stays, also if the app locked in the last moment: the
     * user chose the place, and an older backup there is gone already. Only a file that
     * was cut short is deleted.
     *
     * [bytes] are cleared here and not by [end]. So a lock cannot clear them while they
     * are written, and what is complete is also right.
     */
    private fun save(files: ContentResolver, uri: Uri, transfer: Transfer, bytes: ByteArray) {
        var begun = false
        val saved = try {
            // Before the file is opened, because that empties it.
            if (open !== transfer) throw IOException()
            // The user may have chosen a file that is there. "w" alone may keep its end.
            (files.openOutputStream(uri, "wt") ?: throw IOException()).use { stream ->
                begun = true
                for (start in bytes.indices step PART) {
                    if (open !== transfer) throw IOException()
                    stream.write(bytes, start, minOf(PART, bytes.size - start))
                }
            }
            true
        } catch (_: Exception) {
            false
        } finally {
            bytes.fill(0)
        }
        // After a lock the call has its answer already, and this does nothing.
        main.post { end(transfer, if (saved) "done" else null) }
        if (!saved) {
            if (begun) delete(files, uri) else deleteIfEmpty(files, uri)
        }
    }

    /** A file that has content was there before and belongs to the user. */
    private fun deleteIfEmpty(files: ContentResolver, uri: Uri) {
        val size = try {
            about(files, uri).second
        } catch (_: Exception) {
            null
        }
        if (size == 0L) delete(files, uri)
    }

    private fun delete(files: ContentResolver, uri: Uri) {
        try {
            DocumentsContract.deleteDocument(files, uri)
        } catch (_: Exception) {
            // Not every place allows it.
        }
    }

    /** Name and size, null where the place does not tell. */
    private fun about(files: ContentResolver, uri: Uri): Pair<String?, Long?> {
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        files.query(uri, columns, null, null, null)?.use { row ->
            if (!row.moveToFirst()) return@use
            val name = row.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            val size = row.getColumnIndex(OpenableColumns.SIZE)
            return Pair(
                if (name < 0 || row.isNull(name)) null else row.getString(name),
                if (size < 0 || row.isNull(size)) null else row.getLong(size),
            )
        }
        return Pair(null, null)
    }

    /** Never holds more than one byte too many. */
    private fun read(files: ContentResolver, uri: Uri, transfer: Transfer): Any {
        val most = transfer.maxBytes
        val (name, size) = about(files, uri)
        if (size != null && size > most) return "tooLarge"
        // The size may be missing or wrong, so it is only where the buffer starts.
        var buffer = ByteArray(minOf(maxOf(size ?: 0L, PART.toLong()), most.toLong()).toInt() + 1)
        var count = 0
        (files.openInputStream(uri) ?: throw IOException()).use { stream ->
            while (true) {
                if (open !== transfer) return "cancelled"
                val read = stream.read(buffer, count, buffer.size - count)
                if (read < 0) break
                count += read
                if (count > most) return "tooLarge"
                if (count == buffer.size) {
                    buffer = buffer.copyOf(minOf(count * 2L, most + 1L).toInt())
                }
            }
        }
        return mapOf("name" to (name ?: ""), "bytes" to buffer.copyOf(count))
    }

    private const val PART = 64 * 1024
}
