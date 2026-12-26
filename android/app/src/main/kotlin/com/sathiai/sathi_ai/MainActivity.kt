package com.sathiai.sathi_ai

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.provider.AlarmClock
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

class MainActivity : FlutterActivity() {
    private val channelName = "com.sathiai.sathi_ai/device"
    private var deviceChannel: MethodChannel? = null
    private var beepMuted = false
    private val savedVolumes = mutableMapOf<Int, Int>()
    private val beepStreams = intArrayOf(
        AudioManager.STREAM_NOTIFICATION,
        AudioManager.STREAM_SYSTEM,
    )
    private var pendingSharedText: String? = null
    private var pendingSharedImageBase64: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureShareIntent(intent)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        deviceChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openCamera" -> {
                    val ok = launchIntent(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA))
                        || launchIntent(Intent(MediaStore.ACTION_IMAGE_CAPTURE))
                    result.success(ok)
                }
                "openGallery" -> {
                    val intent = Intent(Intent.ACTION_VIEW).apply { type = "image/*" }
                    result.success(launchIntent(intent))
                }
                "openSettings" -> {
                    result.success(launchIntent(Intent(Settings.ACTION_SETTINGS)))
                }
                "openWifiSettings" -> {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        Intent(Settings.Panel.ACTION_INTERNET_CONNECTIVITY)
                    } else {
                        Intent(Settings.ACTION_WIFI_SETTINGS)
                    }
                    result.success(launchIntent(intent))
                }
                "setTorch" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    result.success(setTorchMode(enable))
                }
                "setAlarm" -> {
                    val hour = call.argument<Int>("hour") ?: 7
                    val minute = call.argument<Int>("minute") ?: 0
                    val label = call.argument<String>("label") ?: "Sathi AI Alarm"
                    val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
                        putExtra(AlarmClock.EXTRA_HOUR, hour)
                        putExtra(AlarmClock.EXTRA_MINUTES, minute)
                        putExtra(AlarmClock.EXTRA_MESSAGE, label)
                        putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                    }
                    result.success(launchIntent(intent))
                }
                "setTimer" -> {
                    val seconds = call.argument<Int>("seconds") ?: 60
                    val label = call.argument<String>("label") ?: "Sathi AI Timer"
                    val intent = Intent(AlarmClock.ACTION_SET_TIMER).apply {
                        putExtra(AlarmClock.EXTRA_LENGTH, seconds)
                        putExtra(AlarmClock.EXTRA_MESSAGE, label)
                        putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                    }
                    result.success(launchIntent(intent))
                }
                "openApp" -> {
                    val query = (call.argument<String>("query") ?: "").trim()
                    result.success(openAppByNameOrPackage(query))
                }
                "setBeepMuted" -> {
                    val mute = call.argument<Boolean>("mute") ?: false
                    result.success(applyBeepMute(mute))
                }
                "consumeSharedContent" -> {
                    val payload = mapOf(
                        "text" to pendingSharedText,
                        "imageBase64" to pendingSharedImageBase64,
                    )
                    pendingSharedText = null
                    pendingSharedImageBase64 = null
                    result.success(payload)
                }
                "scheduleCareNotifications" -> {
                    val enable = call.argument<Boolean>("enable") ?: true
                    val userName = call.argument<String>("userName") ?: "বন্ধু"
                    requestNotificationPermissionIfNeeded()
                    result.success(updateCareAlarms(enable, userName))
                }
                "showCareNotification" -> {
                    val title = call.argument<String>("title") ?: "সাথী AI"
                    val body = call.argument<String>("body") ?: "হাই! আমি আছি, কেমন চলছে?"
                    requestNotificationPermissionIfNeeded()
                    CareAlarmReceiver.showNotification(this, 2001, title, body)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (captureShareIntent(intent)) {
            val payload = mapOf(
                "text" to pendingSharedText,
                "imageBase64" to pendingSharedImageBase64,
            )
            pendingSharedText = null
            pendingSharedImageBase64 = null
            deviceChannel?.invokeMethod("onSharedContent", payload)
        }
    }

    private fun captureShareIntent(intent: Intent?): Boolean {
        if (intent?.action != Intent.ACTION_SEND) return false
        val type = intent.type ?: return false
        if (type.startsWith("text/")) {
            val shared = intent.getStringExtra(Intent.EXTRA_TEXT)
            if (!shared.isNullOrBlank()) {
                pendingSharedText = shared
                return true
            }
        } else if (type.startsWith("image/")) {
            @Suppress("DEPRECATION")
            val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (uri != null) {
                return try {
                    contentResolver.openInputStream(uri)?.use { stream ->
                        val bytes = stream.readBytes()
                        if (bytes.isNotEmpty() && bytes.size <= 4 * 1024 * 1024) {
                            pendingSharedImageBase64 = Base64.encodeToString(bytes, Base64.NO_WRAP)
                            true
                        } else {
                            false
                        }
                    } ?: false
                } catch (_: Exception) {
                    false
                }
            }
        }
        return false
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    901,
                )
            }
        }
    }

    private fun updateCareAlarms(enable: Boolean, userName: String): Boolean {
        return try {
            CareAlarmReceiver.ensureChannel(this)
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager

            val morningIntent = Intent(this, CareAlarmReceiver::class.java).apply {
                putExtra("id", 1001)
                putExtra("title", "সুপ্রভাত $userName ☀️")
                putExtra("body", "আজকের আবহাওয়া, নামাজের সময় আর পেন্ডিং কাজগুলো দেখে নেবে?")
            }
            val morningPi = PendingIntent.getBroadcast(
                this,
                1001,
                morningIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val nightIntent = Intent(this, CareAlarmReceiver::class.java).apply {
                putExtra("id", 1002)
                putExtra("title", "অনেক রাত হয়েছে, $userName 🌙")
                putExtra("body", "এখনও জেগে আছো? একটু রেস্ট নাও, বাকি কাজ কাল সকালে করব।")
            }
            val nightPi = PendingIntent.getBroadcast(
                this,
                1002,
                nightIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            am.cancel(morningPi)
            am.cancel(nightPi)

            if (enable) {
                scheduleDaily(am, morningPi, 9, 0)
                scheduleDaily(am, nightPi, 23, 30)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun scheduleDaily(am: AlarmManager, pi: PendingIntent, hour: Int, minute: Int) {
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        am.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            cal.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pi,
        )
    }

    override fun onPause() {
        super.onPause()
        if (beepMuted) {
            applyBeepMute(false)
        }
    }

    override fun onDestroy() {
        if (beepMuted) {
            applyBeepMute(false)
        }
        super.onDestroy()
    }

    private fun applyBeepMute(mute: Boolean): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (mute && !beepMuted) {
                savedVolumes.clear()
                for (stream in beepStreams) {
                    try {
                        savedVolumes[stream] = am.getStreamVolume(stream)
                        am.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, 0)
                    } catch (_: SecurityException) {
                    } catch (_: Exception) {
                        try {
                            am.setStreamVolume(stream, 0, 0)
                        } catch (_: Exception) {}
                    }
                }
                beepMuted = true
            } else if (!mute && beepMuted) {
                for (stream in beepStreams) {
                    try {
                        am.adjustStreamVolume(stream, AudioManager.ADJUST_UNMUTE, 0)
                        val prev = savedVolumes[stream]
                        if (prev != null && prev > 0) {
                            am.setStreamVolume(stream, prev, 0)
                        }
                    } catch (_: Exception) {}
                }
                savedVolumes.clear()
                beepMuted = false
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun launchIntent(intent: Intent): Boolean {
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun setTorchMode(enable: Boolean): Boolean {
        return try {
            val cm = getSystemService(Context.CAMERA_SERVICE) as CameraManager
            val camId = cm.cameraIdList.firstOrNull { id ->
                val chars = cm.getCameraCharacteristics(id)
                chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true &&
                    chars.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK
            } ?: cm.cameraIdList.firstOrNull() ?: return false
            cm.setTorchMode(camId, enable)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openAppByNameOrPackage(rawQuery: String): Boolean {
        val q = rawQuery.lowercase().trim()
        if (q.isEmpty()) return false

        val aliases = mapOf(
            "youtube" to listOf("com.google.android.youtube"),
            "ইউটিউব" to listOf("com.google.android.youtube"),
            "whatsapp" to listOf("com.whatsapp", "com.whatsapp.w4b"),
            "হোয়াটসঅ্যাপ" to listOf("com.whatsapp", "com.whatsapp.w4b"),
            "হোয়াটসঅ্যাপ" to listOf("com.whatsapp", "com.whatsapp.w4b"),
            "facebook" to listOf("com.facebook.katana", "com.facebook.lite"),
            "ফেসবুক" to listOf("com.facebook.katana", "com.facebook.lite"),
            "messenger" to listOf("com.facebook.orca", "com.facebook.mlite"),
            "মেসেঞ্জার" to listOf("com.facebook.orca", "com.facebook.mlite"),
            "instagram" to listOf("com.instagram.android"),
            "ইনস্টাগ্রাম" to listOf("com.instagram.android"),
            "chrome" to listOf("com.android.chrome"),
            "ক্রোম" to listOf("com.android.chrome"),
            "gmail" to listOf("com.google.android.gm"),
            "maps" to listOf("com.google.android.apps.maps"),
            "ম্যাপ" to listOf("com.google.android.apps.maps"),
            "spotify" to listOf("com.spotify.music"),
            "telegram" to listOf("org.telegram.messenger"),
            "tiktok" to listOf("com.zhiliaoapp.musically", "com.ss.android.ugc.trill"),
            "bkash" to listOf("com.bKash.customerapp"),
            "বিকাশ" to listOf("com.bKash.customerapp"),
            "nagad" to listOf("com.konasl.nagad"),
            "নগদ" to listOf("com.konasl.nagad"),
            "play store" to listOf("com.android.vending"),
            "calculator" to listOf("com.google.android.calculator", "com.android.calculator2"),
            "ক্যালকুলেটর" to listOf("com.google.android.calculator", "com.android.calculator2"),
            "clock" to listOf("com.google.android.deskclock", "com.android.deskclock"),
            "files" to listOf("com.google.android.apps.nbu.files", "com.android.documentsui"),
        )

        val pm = packageManager
        aliases.entries.firstOrNull { (key, _) -> q.contains(key) }?.value?.forEach { pkg ->
            val launch = pm.getLaunchIntentForPackage(pkg)
            if (launch != null && launchIntent(launch)) return true
        }

        val directLaunch = pm.getLaunchIntentForPackage(rawQuery)
        if (directLaunch != null && launchIntent(directLaunch)) return true

        return try {
            val mainIntent = Intent(Intent.ACTION_MAIN, null).addCategory(Intent.CATEGORY_LAUNCHER)
            val apps = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.queryIntentActivities(mainIntent, PackageManager.ResolveInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.queryIntentActivities(mainIntent, 0)
            }
            val matched = apps.firstOrNull { info ->
                val label = info.loadLabel(pm).toString().lowercase()
                label == q || label.contains(q) || q.contains(label)
            }
            if (matched != null) {
                val launch = pm.getLaunchIntentForPackage(matched.activityInfo.packageName)
                launch != null && launchIntent(launch)
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }
}
