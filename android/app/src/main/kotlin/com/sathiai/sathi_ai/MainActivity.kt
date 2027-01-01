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
import android.media.MediaRecorder
import android.net.Uri
import android.app.SearchManager
import android.os.Build
import android.os.SystemClock
import android.provider.AlarmClock
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.view.KeyEvent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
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
    private var mediaRecorder: MediaRecorder? = null
    private var recordingFile: File? = null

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
                "openDisplaySettings" -> {
                    result.success(launchIntent(Intent(Settings.ACTION_DISPLAY_SETTINGS)))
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
                "startAudioRecording" -> {
                    result.success(startNativeAudioRecording())
                }
                "stopAudioRecording" -> {
                    result.success(stopNativeAudioRecording())
                }
                "cancelAudioRecording" -> {
                    releaseRecorder(deleteFile = true)
                    result.success(true)
                }
                "getRecordingAmplitude" -> {
                    val norm = try {
                        val amp = mediaRecorder?.maxAmplitude ?: 0
                        (amp / 18000.0).coerceIn(0.0, 1.0)
                    } catch (_: Exception) {
                        0.0
                    }
                    result.success(norm)
                }
                "adjustVolume" -> {
                    val mode = (call.argument<String>("mode") ?: "").lowercase()
                    val percent = call.argument<Int>("percent")
                    result.success(handleAdjustVolume(mode, percent))
                }
                "mediaControl" -> {
                    val cmd = (call.argument<String>("command") ?: "").lowercase()
                    result.success(handleMediaControl(cmd))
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
                "isAccessibilityEnabled" -> {
                    result.success(SathiAccessibilityService.isServiceEnabled(this))
                }
                "openAccessibilitySettings" -> {
                    result.success(launchIntent(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)))
                }
                "takePhoto" -> {
                    val queued = SathiAccessibilityService.queueAction("capture_photo", initialDelayMs = 1700L)
                    val ok = launchIntent(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA))
                        || launchIntent(Intent(MediaStore.ACTION_IMAGE_CAPTURE))
                    result.success(if (!ok) "ERROR" else if (queued) "AUTO" else "OPENED_ONLY")
                }
                "startVideo" -> {
                    val queued = SathiAccessibilityService.queueAction("start_video", initialDelayMs = 1700L)
                    val ok = launchIntent(Intent(MediaStore.INTENT_ACTION_VIDEO_CAMERA))
                        || launchIntent(Intent(MediaStore.ACTION_VIDEO_CAPTURE))
                    result.success(if (!ok) "ERROR" else if (queued) "AUTO" else "OPENED_ONLY")
                }
                "stopVideo" -> {
                    val queued = SathiAccessibilityService.queueAction(
                        "stop_video",
                        initialDelayMs = 400L,
                        runImmediatelyIfExternal = true,
                    )
                    result.success(queued)
                }
                "seekMedia" -> {
                    val forward = call.argument<Boolean>("forward") ?: true
                    val seconds = (call.argument<Int>("seconds") ?: 10).coerceIn(5, 60)
                    result.success(handleSeekMedia(forward, seconds))
                }
                "openYouTubeSearch" -> {
                    val query = (call.argument<String>("query") ?: "").trim()
                    result.success(openYouTubeSearchNative(query))
                }
                "playYouTubeVideo" -> {
                    val videoId = (call.argument<String>("videoId") ?: "").trim()
                    val query = (call.argument<String>("query") ?: "").trim()
                    result.success(playYouTubeVideoNative(videoId, query))
                }
                "searchInApp" -> {
                    val query = (call.argument<String>("query") ?: "").trim()
                    val app = (call.argument<String>("app") ?: "").trim()
                    result.success(handleSearchInApp(query, app))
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
        releaseRecorder(deleteFile = true)
        if (beepMuted) {
            applyBeepMute(false)
        }
    }

    override fun onDestroy() {
        releaseRecorder(deleteFile = true)
        if (beepMuted) {
            applyBeepMute(false)
        }
        super.onDestroy()
    }

    private fun startNativeAudioRecording(): String {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                902,
            )
            return "NEED_PERMISSION"
        }
        return try {
            releaseRecorder(deleteFile = true)
            val file = File(cacheDir, "sathi_voice_input.m4a")
            recordingFile = file
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioSamplingRate(16000)
                setAudioEncodingBitRate(48000)
                setAudioChannels(1)
                setMaxDuration(45000)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            mediaRecorder = recorder
            "OK"
        } catch (e: Exception) {
            releaseRecorder(deleteFile = true)
            "ERROR:${e.message ?: "unknown"}"
        }
    }

    private fun stopNativeAudioRecording(): String? {
        val file = recordingFile
        val recorder = mediaRecorder ?: return null
        return try {
            recorder.stop()
            recorder.release()
            mediaRecorder = null
            if (file != null && file.exists() && file.length() > 1000L) {
                val b64 = Base64.encodeToString(file.readBytes(), Base64.NO_WRAP)
                file.delete()
                recordingFile = null
                b64
            } else {
                file?.delete()
                recordingFile = null
                null
            }
        } catch (_: Exception) {
            releaseRecorder(deleteFile = true)
            null
        }
    }

    private fun releaseRecorder(deleteFile: Boolean) {
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {}
        try {
            mediaRecorder?.release()
        } catch (_: Exception) {}
        mediaRecorder = null
        if (deleteFile) {
            try {
                recordingFile?.delete()
            } catch (_: Exception) {}
            recordingFile = null
        }
    }

    private fun handleAdjustVolume(mode: String, percent: Int?): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            when (mode) {
                "up" -> am.adjustStreamVolume(
                    AudioManager.STREAM_MUSIC,
                    AudioManager.ADJUST_RAISE,
                    AudioManager.FLAG_SHOW_UI,
                )
                "down" -> am.adjustStreamVolume(
                    AudioManager.STREAM_MUSIC,
                    AudioManager.ADJUST_LOWER,
                    AudioManager.FLAG_SHOW_UI,
                )
                "mute" -> am.adjustStreamVolume(
                    AudioManager.STREAM_MUSIC,
                    AudioManager.ADJUST_MUTE,
                    AudioManager.FLAG_SHOW_UI,
                )
                "unmute" -> am.adjustStreamVolume(
                    AudioManager.STREAM_MUSIC,
                    AudioManager.ADJUST_UNMUTE,
                    AudioManager.FLAG_SHOW_UI,
                )
                "set" -> {
                    val p = (percent ?: 50).coerceIn(0, 100)
                    val target = Math.round(maxVol * (p / 100.0)).toInt().coerceIn(0, maxVol)
                    am.setStreamVolume(AudioManager.STREAM_MUSIC, target, AudioManager.FLAG_SHOW_UI)
                }
                else -> return false
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun handleMediaControl(command: String): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val keyCode = when (command) {
                "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
                "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
                "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
                "prev", "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            }
            val now = SystemClock.uptimeMillis()
            am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
            am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun handleSeekMedia(forward: Boolean, seconds: Int): String {
        // Primary: Accessibility double-tap gesture on YouTube / video player
        if (SathiAccessibilityService.isServiceEnabled(this)) {
            val tapped = SathiAccessibilityService.seekVideo(forward, seconds)
            if (tapped) return "GESTURE"
        }
        // Fallback: dispatch standard media fast-forward / rewind key event
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val keyCode = if (forward) KeyEvent.KEYCODE_MEDIA_FAST_FORWARD else KeyEvent.KEYCODE_MEDIA_REWIND
            val now = SystemClock.uptimeMillis()
            am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
            am.dispatchMediaKeyEvent(KeyEvent(now, now + 80L, KeyEvent.ACTION_UP, keyCode, 0))
            "MEDIA_KEY"
        } catch (_: Exception) {
            "ERROR"
        }
    }

    private fun openYouTubeSearchNative(query: String): Boolean {
        if (query.isEmpty()) return openAppByNameOrPackage("youtube")
        val searchIntent = Intent(Intent.ACTION_SEARCH).apply {
            setPackage("com.google.android.youtube")
            putExtra(SearchManager.QUERY, query)
        }
        if (launchIntent(searchIntent)) return true
        val webUri = Uri.parse("https://www.youtube.com/results?search_query=${Uri.encode(query)}")
        return launchIntent(Intent(Intent.ACTION_VIEW, webUri))
    }

    private fun playYouTubeVideoNative(videoId: String, query: String): String {
        if (videoId.isNotEmpty()) {
            val appIntent = Intent(Intent.ACTION_VIEW, Uri.parse("vnd.youtube:$videoId")).apply {
                setPackage("com.google.android.youtube")
            }
            if (launchIntent(appIntent)) return "PLAYED"
            val webIntent = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.youtube.com/watch?v=$videoId"))
            if (launchIntent(webIntent)) return "PLAYED"
        }
        val queued = SathiAccessibilityService.queueAction(
            type = "youtube_click_first_video",
            query = query,
            initialDelayMs = 1500L,
        )
        val opened = openYouTubeSearchNative(query)
        return if (!opened) "ERROR" else if (queued) "AUTO_CLICK" else "SEARCH_ONLY"
    }

    private fun handleSearchInApp(query: String, app: String): String {
        val lowerApp = app.lowercase().trim()
        if (lowerApp.contains("youtube") || lowerApp.contains("ইউটিউব")) {
            return if (openYouTubeSearchNative(query)) "YOUTUBE_SEARCH" else "ERROR"
        }
        if (lowerApp.contains("google") || lowerApp.contains("গুগল") || lowerApp.contains("web") || lowerApp.contains("chrome")) {
            val uri = Uri.parse("https://www.google.com/search?q=${Uri.encode(query)}")
            return if (launchIntent(Intent(Intent.ACTION_VIEW, uri))) "WEB_SEARCH" else "ERROR"
        }
        if (lowerApp.contains("map") || lowerApp.contains("ম্যাপ")) {
            val uri = Uri.parse("https://www.google.com/maps/search/?api=1&query=${Uri.encode(query)}")
            return if (launchIntent(Intent(Intent.ACTION_VIEW, uri))) "WEB_SEARCH" else "ERROR"
        }
        if (lowerApp.contains("play store") || lowerApp.contains("প্লে স্টোর")) {
            val uri = Uri.parse("market://search?q=${Uri.encode(query)}")
            if (launchIntent(Intent(Intent.ACTION_VIEW, uri))) return "APP_SEARCH"
        }

        if (!SathiAccessibilityService.isServiceEnabled(this)) {
            if (app.isNotEmpty()) openAppByNameOrPackage(app)
            return "NEED_ACCESSIBILITY"
        }
        val runNow = app.isEmpty()
        val queued = SathiAccessibilityService.queueAction(
            type = "search_in_app",
            query = query,
            initialDelayMs = if (runNow) 600L else 1400L,
            runImmediatelyIfExternal = runNow,
        )
        if (app.isNotEmpty()) {
            val opened = openAppByNameOrPackage(app)
            if (!opened) return "ERROR"
        }
        return if (queued) "AUTO" else "NEED_ACCESSIBILITY"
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
