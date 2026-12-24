package com.softxware.regula

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Blank preview in the app switcher. Also blocks screenshots and casting.
        // Set in every diary and without a lock, see docs/session.md.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        super.onCreate(savedInstanceState)
    }

    override fun onStop() {
        // Before Flutter hears of it, so that Dart always finds the time.
        AppShell.enteredBackground()
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        KeyVaultStore.register(this, flutterEngine.dartExecutor.binaryMessenger)
        AppShell.register(this, flutterEngine.dartExecutor.binaryMessenger)
        LocalNotifications.register(this, flutterEngine.dartExecutor.binaryMessenger)
        FileExchange.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        LocalNotifications.release()
        FileExchange.close()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("The replacement needs a package that the app does not have.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!FileExchange.onAnswer(this, requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        LocalNotifications.onPermissionAnswer(this, requestCode, grantResults)
    }
}
