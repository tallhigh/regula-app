package com.softxware.regula

import android.annotation.SuppressLint
import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.GeneralSecurityException
import java.security.KeyStore
import java.security.ProviderException
import java.security.UnrecoverableKeyException
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Hardware backed storage for `lib/services/key_vault`. No key logic lives here.
 *
 * Each item is a file in `noBackupFilesDir`, sealed with an AES-256-GCM key that
 * never leaves Android Keystore. The key is in StrongBox when the device has one,
 * otherwise in the TEE. On Android 15 and higher it works only while the device is
 * unlocked; Android 12 to 14 can lose such keys, so the flag is not set there.
 *
 * The biometric item has its own key: strong biometrics for every use, no device
 * credential, invalidated when a new biometric is enrolled. A new item gets a
 * second file and key, so the old ones stay until the new item is stored.
 *
 * Errors carry a code only, never a value or a system message.
 */
class KeyVaultStore private constructor(private val activity: Activity) :
    MethodChannel.MethodCallHandler {

    companion object {
        private const val ITEM_KEY = "regula.vault"
        private val BIOMETRIC_ITEMS = listOf("bio", "bio2")
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val IV_LENGTH = 12
        private const val TAG_BITS = 128

        /** `SlotContent.length` in Dart, and its sealed form: GCM adds no padding. */
        private const val BIOMETRIC_LENGTH = 65
        private const val SEALED_BIOMETRIC_LENGTH = IV_LENGTH + BIOMETRIC_LENGTH + TAG_BITS / 8

        /** Sensors stop after about 30 seconds, but not every device reports it. */
        private const val PROMPT_LIMIT_MS = 60_000L

        fun register(activity: Activity, messenger: BinaryMessenger) {
            MethodChannel(messenger, "regula/key_vault")
                .setMethodCallHandler(KeyVaultStore(activity))
        }
    }

    private class Failure(val code: String) : Exception()

    // Keystore calls block, StrongBox ones for a noticeable time.
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val folder = File(activity.noBackupFilesDir, "kv")

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val reply: (Any?) -> Unit = { value ->
            main.post {
                try {
                    // Encodes, and so copies, before it returns.
                    result.success(value)
                } finally {
                    wipe(value)
                }
            }
        }
        worker.execute {
            try {
                handle(call, result, reply)
            } catch (failure: Failure) {
                main.post { result.error(failure.code, null, null) }
            } catch (_: Exception) {
                val code = if (isDeviceLocked()) "locked" else "storage"
                main.post { result.error(code, null, null) }
            }
        }
    }

    private fun wipe(value: Any?) {
        when (value) {
            is ByteArray -> value.fill(0)
            is Map<*, *> -> value.values.forEach(::wipe)
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result, reply: (Any?) -> Unit) {
        when (call.method) {
            "read" -> reply(read(call.argument("item")!!))
            "write" -> {
                write(call.argument("item")!!, call.argument("bytes")!!)
                reply(null)
            }
            "delete" -> {
                delete(call.argument("item")!!)
                reply(null)
            }
            // Uninstalling removes both the files and the Keystore keys, so
            // nothing can be left over from an earlier install.
            "hasInstallMarker" -> reply(true)
            "writeInstallMarker" -> reply(null)
            // Counts while asleep, unlike uptimeMillis.
            "uptime" -> reply(SystemClock.elapsedRealtime())
            "biometricState" -> reply(biometricState())
            "writeBiometric" -> writeBiometric(call, reply)
            "readBiometric" -> readBiometric(call, reply)
            "deleteBiometric" -> {
                deleteBiometric()
                reply(null)
            }
            else -> main.post { result.notImplemented() }
        }
    }

    // Items

    private val keyStore: KeyStore by lazy {
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    }

    /** The write is atomic: a crash leaves the old content. */
    private fun file(item: String) = AtomicFile(File(folder, item))

    private fun exists(item: String) = File(folder, item).exists() ||
        File(folder, "$item.bak").exists()

    private fun read(item: String): ByteArray? {
        if (!exists(item)) return null
        val key = key(ITEM_KEY) ?: throw Failure("damaged")
        return open(item, decryptCipher(key, item), file(item).readFully())
    }

    /** Clears [bytes], also when it fails. */
    private fun write(item: String, bytes: ByteArray) {
        try {
            // A new key next to old files would lock them for good.
            val key = key(ITEM_KEY)
                ?: if (folder.list().isNullOrEmpty()) createItemKey() else throw Failure("damaged")
            seal(item, encryptCipher(key), bytes)
        } finally {
            bytes.fill(0)
        }
    }

    private fun seal(item: String, cipher: Cipher, bytes: ByteArray) {
        cipher.updateAAD(item.toByteArray())
        val sealed = cipher.iv + cipher.doFinal(bytes)
        folder.mkdirs()
        val file = file(item)
        val stream = file.startWrite()
        try {
            stream.write(sealed)
            stream.flush()
            stream.fd.sync()
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
        file.finishWrite(stream)
        // finishWrite only logs a failed close or rename, so the result is read back.
        if (!file.readFully().contentEquals(sealed)) throw Failure("storage")
    }

    private fun delete(item: String) {
        file(item).delete()
        // AtomicFile does not report a failed delete.
        if (exists(item)) throw Failure("storage")
    }

    private fun open(item: String, cipher: Cipher, sealed: ByteArray): ByteArray {
        cipher.updateAAD(item.toByteArray())
        return try {
            cipher.doFinal(sealed, IV_LENGTH, sealed.size - IV_LENGTH)
        } catch (_: AEADBadTagException) {
            throw Failure("damaged")
        }
    }

    // The random IV is made by Keystore; it rejects one given by the app.
    private fun encryptCipher(key: SecretKey): Cipher =
        Cipher.getInstance(TRANSFORMATION).apply { init(Cipher.ENCRYPT_MODE, key) }

    private fun decryptCipher(key: SecretKey, item: String): Cipher {
        val sealed = file(item).readFully()
        if (sealed.size <= IV_LENGTH) throw Failure("damaged")
        return Cipher.getInstance(TRANSFORMATION).apply {
            init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, sealed, 0, IV_LENGTH))
        }
    }

    // Keys

    private fun key(alias: String): SecretKey? = keyStore.getKey(alias, null) as SecretKey?

    private fun createItemKey() = createKey(ITEM_KEY) {
        if (Build.VERSION.SDK_INT >= 35) setUnlockedDeviceRequired(true)
    }

    private fun createBiometricKey(item: String) = createKey(biometricAlias(item)) {
        setUserAuthenticationRequired(true)
        setInvalidatedByBiometricEnrollment(true)
        // Before Android 11 the default is the same: every use, biometrics only.
        if (Build.VERSION.SDK_INT >= 30) {
            setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
        }
    }

    private fun createKey(
        alias: String,
        limits: KeyGenParameterSpec.Builder.() -> Unit,
    ): SecretKey {
        fun generate(strongBox: Boolean): SecretKey {
            val spec = KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .apply(limits)
                .apply { if (strongBox && Build.VERSION.SDK_INT >= 28) setIsStrongBoxBacked(true) }
                .build()
            return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
                .apply { init(spec) }
                .generateKey()
        }

        val hasStrongBox = Build.VERSION.SDK_INT >= 28 &&
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)
        if (hasStrongBox) {
            try {
                return generate(strongBox = true)
            } catch (_: ProviderException) {
                // Full or without AES-256: the TEE is next.
            }
        }
        return generate(strongBox = false)
    }

    private fun isDeviceLocked() =
        (activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isDeviceLocked

    // Biometrics. The platform prompt needs Android 9, older versions use the PIN.

    @SuppressLint("MissingPermission", "SwitchIntDef")
    private fun canUseBiometrics(): Boolean = when {
        Build.VERSION.SDK_INT >= 30 -> biometricManager().canAuthenticate(
            BiometricManager.Authenticators.BIOMETRIC_STRONG,
        ) == BiometricManager.BIOMETRIC_SUCCESS
        Build.VERSION.SDK_INT == 29 -> {
            @Suppress("DEPRECATION")
            biometricManager().canAuthenticate() == BiometricManager.BIOMETRIC_SUCCESS
        }
        // Android 9 has no query. Creating the key fails when nothing is enrolled.
        Build.VERSION.SDK_INT == 28 ->
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        else -> false
    }

    @RequiresApi(29)
    private fun biometricManager() = activity.getSystemService(BiometricManager::class.java)

    private fun biometricState() = when {
        !canUseBiometrics() -> "unavailable"
        currentBiometricItem() != null -> "enabled"
        else -> "available"
    }

    private fun biometricAlias(item: String) = "regula.vault.$item"

    /**
     * False for the short file that is left if the app stops while writing. Up to
     * Android 10 AtomicFile writes a new file in place, later ones rename it.
     */
    private fun isWhole(item: String) =
        File(folder, item).let { it.isFile && it.length() == SEALED_BIOMETRIC_LENGTH.toLong() }

    /**
     * The newest whole item. Two are left if the app stopped before the old one
     * was deleted, or deleting it failed. They open the same vault.
     */
    private fun currentBiometricItem() =
        BIOMETRIC_ITEMS.filter(::isWhole).maxByOrNull { File(folder, it).lastModified() }

    /** Tries both before it reports a failure. */
    private fun deleteBiometric() =
        BIOMETRIC_ITEMS.map { runCatching { deleteBiometric(it) } }.forEach { it.getOrThrow() }

    /** Without its key a file that cannot be deleted opens nothing. */
    private fun deleteBiometric(item: String) = try {
        delete(item)
    } finally {
        keyStore.deleteEntry(biometricAlias(item))
    }

    /**
     * Clears the plain bytes on every way out: done, cancelled, refused or failed.
     * The other item is deleted only after the new one is stored and read back.
     */
    private fun writeBiometric(call: MethodCall, reply: (Any?) -> Unit) {
        val bytes = call.argument<ByteArray>("bytes")!!
        val new = BIOMETRIC_ITEMS.first { it != currentBiometricItem() }
        val cipher = try {
            // Another length would never be read again.
            check(bytes.size == BIOMETRIC_LENGTH)
            if (Build.VERSION.SDK_INT >= 28 && canUseBiometrics()) {
                deleteBiometric(new)
                newBiometricCipher(new)
            } else {
                null
            }
        } catch (error: Exception) {
            bytes.fill(0)
            throw error
        }
        if (Build.VERSION.SDK_INT < 28 || cipher == null) {
            bytes.fill(0)
            return reply("unavailable")
        }
        prompt(call, cipher) { outcome ->
            try {
                if (outcome == "done") {
                    seal(new, cipher, bytes)
                    BIOMETRIC_ITEMS.filter { it != new }
                        .forEach { runCatching { deleteBiometric(it) } }
                } else {
                    runCatching { deleteBiometric(new) }
                }
            } finally {
                bytes.fill(0)
            }
            reply(outcome)
        }
    }

    private fun newBiometricCipher(item: String): Cipher? = try {
        encryptCipher(createBiometricKey(item))
    } catch (_: GeneralSecurityException) {
        null
    } catch (_: ProviderException) {
        null
    }

    private fun readBiometric(call: MethodCall, reply: (Any?) -> Unit) {
        fun finish(outcome: String, bytes: ByteArray? = null) =
            reply(mapOf("outcome" to outcome, "bytes" to bytes))

        if (Build.VERSION.SDK_INT < 28) return finish("unavailable")
        val (item, cipher) = openableBiometricItem() ?: return finish("invalidated")
        prompt(call, cipher) { outcome ->
            if (outcome != "done") return@prompt finish(outcome)
            val bytes = try {
                open(item, cipher, file(item).readFully())
            } catch (_: Failure) {
                // Whole but damaged. The next try reads the other item, if any.
                deleteBiometric(item)
                val left = currentBiometricItem() != null
                return@prompt finish(if (left) "unavailable" else "invalidated")
            }
            finish(outcome, bytes)
        }
    }

    /** Deletes unfinished items and those whose key is gone, then takes the next. */
    private fun openableBiometricItem(): Pair<String, Cipher>? {
        BIOMETRIC_ITEMS.filterNot(::isWhole).forEach { runCatching { deleteBiometric(it) } }
        while (true) {
            val item = currentBiometricItem() ?: return null
            try {
                key(biometricAlias(item))?.let { return item to decryptCipher(it, item) }
            } catch (_: KeyPermanentlyInvalidatedException) {
            } catch (_: UnrecoverableKeyException) {
            }
            deleteBiometric(item)
        }
    }

    /**
     * [done] runs once on the worker, at the latest after [PROMPT_LIMIT_MS]. The
     * vault does nothing else until then, not even check a PIN.
     */
    @RequiresApi(28)
    @SuppressLint("MissingPermission")
    private fun prompt(call: MethodCall, cipher: Cipher, done: (String) -> Unit) {
        val answered = AtomicBoolean()
        val finish = { outcome: String ->
            if (!answered.getAndSet(true)) {
                worker.execute {
                    try {
                        done(outcome)
                    } catch (_: Exception) {
                        if (outcome != "unavailable") done("unavailable")
                    }
                }
            }
        }
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) =
                finish("done")

            override fun onAuthenticationError(code: Int, message: CharSequence) = finish(
                when (code) {
                    BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT,
                    BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT_PERMANENT,
                    -> "lockedOut"
                    BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED,
                    BiometricPrompt.BIOMETRIC_ERROR_CANCELED,
                    BiometricPrompt.BIOMETRIC_ERROR_TIMEOUT,
                    -> "cancelled"
                    else -> "unavailable"
                },
            )
        }
        val signal = CancellationSignal()
        main.post {
            main.postDelayed({
                if (!answered.get()) {
                    signal.cancel()
                    finish("cancelled")
                }
            }, PROMPT_LIMIT_MS)
            try {
                BiometricPrompt.Builder(activity)
                    .setTitle(call.argument<String>("title")!!)
                    .setNegativeButton(call.argument<String>("cancel")!!, activity.mainExecutor) { _, _ ->
                        finish("cancelled")
                    }
                    .apply {
                        if (Build.VERSION.SDK_INT >= 30) {
                            setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
                        }
                    }
                    .build()
                    .authenticate(
                        BiometricPrompt.CryptoObject(cipher),
                        signal,
                        activity.mainExecutor,
                        callback,
                    )
            } catch (_: Exception) {
                finish("unavailable")
            }
        }
    }
}
