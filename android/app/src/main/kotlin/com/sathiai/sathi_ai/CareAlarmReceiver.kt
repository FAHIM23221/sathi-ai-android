package com.sathiai.sathi_ai

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

class CareAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra("title") ?: "সাথী AI"
        val body = intent.getStringExtra("body") ?: "কেমন আছো? একটু খোঁজ নিতে এলাম!"
        val notifId = intent.getIntExtra("id", 1001)
        showNotification(context, notifId, title, body)
    }

    companion object {
        const val CHANNEL_ID = "sathi_care_channel"

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Sathi AI Care & Reminders",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ).apply {
                        description = "সকালের ব্রিফিং, রাতের কেয়ার ও রিমাইন্ডার নোটিফিকেশন"
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }

        fun showNotification(context: Context, id: Int, title: String, body: String) {
            ensureChannel(context)
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                id,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            try {
                nm.notify(id, notification)
            } catch (_: SecurityException) {
                // Notification permission not granted on Android 13+
            }
        }
    }
}
