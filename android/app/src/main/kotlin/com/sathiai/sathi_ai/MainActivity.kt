package com.sathiai.sathi_ai

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.os.Build
import android.provider.AlarmClock
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.sathiai.sathi_ai/device"
    private var beepMuted = false
    private val savedVolumes = mutableMapOf<Int, Int>()
    private val beepStreams = intArrayOf(
        AudioManager.STREAM_NOTIFICATION,
        AudioManager.STREAM_SYSTEM,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openCamera" -> {
                        val ok = launchIntent(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA))
                            || launchIntent(Intent(MediaStore.ACTION_IMAGE_CAPTURE))
                        result.success(ok)
                    }
                    "openGallery" -> {
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            type = "image/*"
                        }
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
                    else -> result.notImplemented()
                }
            }
    }

    override fun onPause() {
        super.onPause()
        // Never leave the user's notification/system streams muted when leaving the app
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
                        // DND restricted on some devices; ignore cleanly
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
            "files" to listOf("com.google.android.apps.nbu.files", "com.android.documentsui")
        )

        val pm = packageManager

        // 1. Check direct alias match
        aliases.entries.firstOrNull { (key, _) -> q.contains(key) }?.value?.forEach { pkg ->
            val launch = pm.getLaunchIntentForPackage(pkg)
            if (launch != null && launchIntent(launch)) return true
        }

        // 2. Check if caller passed a raw package name
        val directLaunch = pm.getLaunchIntentForPackage(rawQuery)
        if (directLaunch != null && launchIntent(directLaunch)) return true

        // 3. Scan installed launcher apps by display label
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
