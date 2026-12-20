package com.example.water_level_monitor

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createAlertChannel()
    }

    // "alerts": high importance (sound + heads-up). Pushes from the Cloud
    // Function onAlertCreated set android.notification.channelId = "alerts".
    private fun createAlertChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "alerts", "Alerts", NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Motor faults, low water and other hub alerts"
            enableVibration(true)
        }
        getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
    }
}
