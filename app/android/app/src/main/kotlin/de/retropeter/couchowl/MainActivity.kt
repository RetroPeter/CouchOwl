package de.retropeter.couchowl

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.os.PowerManager
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Freigaben für die Musik im Hintergrund: Ab Android 13 zeigt das System die Steuerung
 * (Benachrichtigung, Sperrbildschirm) nur mit Benachrichtigungs-Erlaubnis, und ohne
 * Akku-Ausnahme beenden manche Hersteller wie ColorOS die Wiedergabe nach einer Weile.
 */
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "couchowl/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "notifications" -> requestNotifications()
                    "battery" -> requestBatteryExemption()
                    else -> {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                }
                result.success(null)
            }
        // Freier Platz für den Puffer des Players auf dem Gerät
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "couchowl/storage")
            .setMethodCallHandler { call, result ->
                val path = call.arguments as? String
                if (call.method == "freeBytes" && path != null) {
                    result.success(StatFs(path).availableBytes)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun requestNotifications() {
        // Nach zweimaliger Ablehnung blendet Android den Dialog selbst nicht mehr ein
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    private fun requestBatteryExemption() {
        val power = getSystemService(PowerManager::class.java)
        if (power.isIgnoringBatteryOptimizations(packageName)) return
        startActivity(
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
        )
    }
}
