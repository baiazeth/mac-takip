package com.baiazeth.mac_takip

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.baiazeth.mac_takip/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getStorage" -> {
                    val key = call.argument<String>("key") ?: ""
                    val prefs = getSharedPreferences("mac_takip", Context.MODE_PRIVATE)
                    result.success(prefs.getString(key, null))
                }
                "setStorage" -> {
                    val key = call.argument<String>("key") ?: ""
                    val value = call.argument<String>("value") ?: ""
                    val prefs = getSharedPreferences("mac_takip", Context.MODE_PRIVATE)
                    prefs.edit().putString(key, value).apply()
                    result.success(null)
                }
                "requestNotificationPermission" -> {
                    result.success(requestNotificationPermission())
                }
                "notify" -> {
                    val title = call.argument<String>("title") ?: "Maç Takip"
                    val body = call.argument<String>("body") ?: ""
                    result.success(postNotification(title, body))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT >= 33) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) {
                try {
                    requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        1001
                    )
                } catch (e: Exception) {
                }
            }
            return granted
        }
        return true
    }

    private fun postNotification(title: String, body: String): Boolean {
        try {
            if (Build.VERSION.SDK_INT >= 33) {
                val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                if (!granted) return false
            }
            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channelId = "mac_takip_alerts"
            if (Build.VERSION.SDK_INT >= 26) {
                val channel = NotificationChannel(
                    channelId,
                    "Maç Takip Uyarıları",
                    NotificationManager.IMPORTANCE_HIGH
                )
                channel.description = "Gol ve maç başlangıç/bitiş uyarıları"
                manager.createNotificationChannel(channel)
            }
            val builder: Notification.Builder =
                if (Build.VERSION.SDK_INT >= 26) {
                    Notification.Builder(this, channelId)
                } else {
                    @Suppress("DEPRECATION")
                    Notification.Builder(this)
                }
            val notification = builder
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .build()
            val id = (System.currentTimeMillis() % 100000).toInt()
            manager.notify(id, notification)
            return true
        } catch (e: Exception) {
            return false
        }
    }
}
