package com.sathiai.sathi_ai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.ComponentName
import android.content.Context
import android.graphics.Path
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

class SathiAccessibilityService : AccessibilityService() {

    private val handler = Handler(Looper.getMainLooper())
    private var retryRunnable: Runnable? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        if (instance === this) instance = null
        clearPendingTask()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        clearPendingTask()
        super.onDestroy()
    }

    override fun onInterrupt() {}

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val task = pendingTask ?: return
        if (System.currentTimeMillis() > task.expiresAtMs) {
            pendingTask = null
            return
        }
        val pkg = event?.packageName?.toString() ?: rootInActiveWindow?.packageName?.toString() ?: return
        if (pkg == packageName) return

        // Execute once the target app finishes appearing
        if (event?.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            scheduleAttempt(task, delayMs = task.initialDelayMs)
        }
    }

    private fun scheduleAttempt(task: PendingTask, delayMs: Long) {
        retryRunnable?.let { handler.removeCallbacks(it) }
        val r = Runnable {
            val active = pendingTask ?: return@Runnable
            if (active.id != task.id) return@Runnable
            if (System.currentTimeMillis() > active.expiresAtMs) {
                pendingTask = null
                return@Runnable
            }
            val done = runTask(active)
            if (done) {
                pendingTask = null
            } else if (active.attemptsLeft > 0) {
                active.attemptsLeft--
                scheduleAttempt(active, delayMs = 650L)
            } else {
                pendingTask = null
            }
        }
        retryRunnable = r
        handler.postDelayed(r, delayMs)
    }

    private fun runTask(task: PendingTask): Boolean {
        val root = rootInActiveWindow ?: return false
        val currentPkg = root.packageName?.toString() ?: return false
        if (currentPkg == packageName && task.requiresExternalApp) return false

        return when (task.type) {
            "capture_photo" -> clickCameraShutter(root, videoMode = false)
            "start_video" -> clickCameraShutter(root, videoMode = true)
            "stop_video" -> clickStopVideo(root)
            "search_in_app" -> performInAppSearch(root, task.query ?: "")
            "youtube_click_first_video" -> clickFirstYouTubeVideo(root, currentPkg)
            else -> true
        }
    }

    private fun clickCameraShutter(root: AccessibilityNodeInfo, videoMode: Boolean): Boolean {
        val idHints = if (videoMode) {
            listOf("shutter", "record", "video_button", "camera_video", "btn_video", "take_video", "capture_button")
        } else {
            listOf("shutter", "capture_button", "take_photo", "btn_shutter", "camera_capture", "photo_button", "normal_capture", "center_button")
        }
        val textHints = if (videoMode) {
            listOf("start recording", "record video", "record", "shutter", "take video", "ভিডিও শুরু", "রেকর্ড", "ভিডিও")
        } else {
            listOf("take photo", "take picture", "capture photo", "capture", "shutter", "ছবি তুল", "ছবি", "photo")
        }
        val excludeHints = if (videoMode) {
            listOf("switch", "flip", "front", "rear", "settings", "flash", "timer", "gallery", "thumbnail", "filter", "zoom", "mode", "photo")
        } else {
            listOf("switch", "flip", "front", "rear", "settings", "flash", "timer", "gallery", "thumbnail", "filter", "zoom", "mode")
        }

        val candidates = mutableListOf<AccessibilityNodeInfo>()
        collectNodes(root, candidates)

        // Pass 1: exact-ish viewId match
        val byId = candidates.firstOrNull { node ->
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val isBad = excludeHints.any { vid.contains(it) || desc.contains(it) }
            !isBad && idHints.any { vid.contains(it) } && isVisibleAndLargeEnough(node, 48)
        }
        if (byId != null && clickNodeOrParent(byId)) return true

        // Pass 2: contentDescription / text match
        val byDesc = candidates.firstOrNull { node ->
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val isBad = excludeHints.any { desc.contains(it) || vid.contains(it) }
            !isBad && textHints.any { desc.contains(it) } && isVisibleAndLargeEnough(node, 40)
        }
        if (byDesc != null && clickNodeOrParent(byDesc)) return true

        return false
    }

    private fun clickStopVideo(root: AccessibilityNodeInfo): Boolean {
        val stopHints = listOf("stop recording", "stop video", "stop", "pause recording", "বন্ধ", "থামাও", "shutter", "record")
        val excludeHints = listOf("switch", "flip", "front", "rear", "settings", "flash", "zoom")
        val candidates = mutableListOf<AccessibilityNodeInfo>()
        collectNodes(root, candidates)

        val match = candidates.firstOrNull { node ->
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val isBad = excludeHints.any { desc.contains(it) || vid.contains(it) }
            !isBad && stopHints.any { desc.contains(it) || vid.contains(it) } && isVisibleAndLargeEnough(node, 40)
        }
        return match != null && clickNodeOrParent(match)
    }

    private fun performInAppSearch(root: AccessibilityNodeInfo, query: String): Boolean {
        val cleanQuery = query.trim()
        if (cleanQuery.isEmpty()) return true

        val candidates = mutableListOf<AccessibilityNodeInfo>()
        collectNodes(root, candidates)

        // Step 1: If an editable search input is already visible, fill and submit!
        val editNode = candidates.firstOrNull { node ->
            val cls = (node.className ?: "").toString().lowercase()
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val isInput = node.isEditable || cls.contains("edittext") || cls.contains("autocompletetextview")
            isInput && (node.isFocused || vid.contains("search") || desc.contains("search") || desc.contains("সার্চ") || desc.contains("খুঁজ") || cls.contains("edittext"))
        }

        if (editNode != null) {
            editNode.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
            val args = Bundle().apply {
                putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, cleanQuery)
            }
            val setOk = editNode.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
            if (setOk) {
                handler.postDelayed({
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        editNode.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id)
                    } else {
                        // Try clicking a search/submit button or first suggestion
                        val refreshed = rootInActiveWindow ?: return@postDelayed
                        val nodes = mutableListOf<AccessibilityNodeInfo>()
                        collectNodes(refreshed, nodes)
                        val submit = nodes.firstOrNull { n ->
                            val d = ((n.contentDescription ?: "").toString() + " " + (n.text ?: "").toString()).lowercase()
                            val v = (n.viewIdResourceName ?: "").lowercase()
                            (d.contains("search") || d.contains("go") || v.contains("search_go_btn") || v.contains("search_btn")) && !n.isEditable
                        }
                        if (submit != null) clickNodeOrParent(submit)
                    }
                }, 320L)
                return true
            }
        }

        // Step 2: Otherwise find and click a search icon / bar button to reveal the EditText
        val searchTrigger = candidates.firstOrNull { node ->
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val looksLikeSearch = desc.contains("search") ||
                desc.contains("সার্চ") ||
                desc.contains("খুঁজ") ||
                vid.contains("menu_item_search") ||
                vid.contains("search_box") ||
                vid.contains("search_bar") ||
                vid.contains("search_icon") ||
                vid.contains("search_button")
            looksLikeSearch && isVisibleAndLargeEnough(node, 24)
        }
        if (searchTrigger != null && clickNodeOrParent(searchTrigger)) {
            // Keep task pending so next retry fills the newly opened EditText!
            return false
        }
        return false
    }

    private fun clickFirstYouTubeVideo(root: AccessibilityNodeInfo, pkg: String): Boolean {
        if (!pkg.contains("youtube")) return false
        val dm = resources.displayMetrics
        val minWidth = (dm.widthPixels * 0.55f).toInt()
        val candidates = mutableListOf<AccessibilityNodeInfo>()
        collectNodes(root, candidates)

        val videoNode = candidates.firstOrNull { node ->
            val rect = Rect()
            node.getBoundsInScreen(rect)
            val desc = ((node.contentDescription ?: "").toString() + " " + (node.text ?: "").toString()).lowercase()
            val isAdOrFilter = desc.contains("sponsored") || desc.contains("ad ·") || desc.contains("filters") || desc.contains("subscribe")
            val isGoodSize = rect.width() >= minWidth && rect.height() >= 180 && rect.top >= (dm.heightPixels * 0.14f) && rect.bottom <= (dm.heightPixels * 0.90f)
            val hasMediaDesc = desc.contains("minute") || desc.contains("second") || desc.contains("views") || desc.contains("মিনিট") || desc.contains("সেকেন্ড") || desc.contains("play video")
            !isAdOrFilter && isGoodSize && (node.isClickable || hasMediaDesc) && hasMediaDesc
        } ?: candidates.firstOrNull { node ->
            val rect = Rect()
            node.getBoundsInScreen(rect)
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val isGoodSize = rect.width() >= minWidth && rect.height() >= 200 && rect.top >= (dm.heightPixels * 0.16f)
            node.isClickable && isGoodSize && (vid.contains("thumbnail") || vid.contains("video"))
        }

        return videoNode != null && clickNodeOrParent(videoNode)
    }

    private fun performSeekGesture(forward: Boolean, seconds: Int): Boolean {
        val root = rootInActiveWindow ?: return false
        val pkg = root.packageName?.toString() ?: ""
        if (pkg == packageName) return false

        val dm = resources.displayMetrics
        val w = dm.widthPixels.toFloat()
        val h = dm.heightPixels.toFloat()
        val isLandscape = w > h

        val bounds = findPlayerBounds(root, w.toInt(), h.toInt())
        val tapX: Float
        val tapY: Float
        if (bounds != null) {
            tapX = if (forward) bounds.left + bounds.width() * 0.80f else bounds.left + bounds.width() * 0.20f
            tapY = bounds.exactCenterY()
        } else {
            tapX = if (forward) w * 0.80f else w * 0.20f
            tapY = if (isLandscape) h * 0.50f else h * 0.24f
        }

        // YouTube skips 10s per tap after the initial tap in a double-tap sequence
        val skipSteps = ((seconds + 5) / 10).coerceIn(1, 6)
        val totalTaps = skipSteps + 1

        val builder = GestureDescription.Builder()
        for (i in 0 until totalTaps) {
            val path = Path().apply { moveTo(tapX, tapY) }
            val start = i * 135L
            builder.addStroke(GestureDescription.StrokeDescription(path, start, 40L))
        }
        return dispatchGesture(builder.build(), null, null)
    }

    private fun findPlayerBounds(root: AccessibilityNodeInfo, screenW: Int, screenH: Int): Rect? {
        val playerIds = listOf(
            "watch_player",
            "player_view",
            "player_fragment_container",
            "exo_content_frame",
            "player_container",
            "video_player",
            "video_view",
        )
        val candidates = mutableListOf<AccessibilityNodeInfo>()
        collectNodes(root, candidates)
        for (node in candidates) {
            val vid = (node.viewIdResourceName ?: "").lowercase()
            val cls = (node.className ?: "").toString().lowercase()
            if (playerIds.any { vid.contains(it) } || cls.contains("videoview")) {
                val rect = Rect()
                node.getBoundsInScreen(rect)
                if (rect.width() >= screenW * 0.5 && rect.height() >= 180 && rect.height() <= screenH) {
                    return rect
                }
            }
        }
        return null
    }

    private fun collectNodes(node: AccessibilityNodeInfo?, out: MutableList<AccessibilityNodeInfo>) {
        if (node == null || out.size > 400) return
        out.add(node)
        for (i in 0 until node.childCount) {
            collectNodes(node.getChild(i), out)
        }
    }

    private fun isVisibleAndLargeEnough(node: AccessibilityNodeInfo, minPx: Int): Boolean {
        val rect = Rect()
        node.getBoundsInScreen(rect)
        return node.isVisibleToUser && rect.width() >= minPx && rect.height() >= minPx
    }

    private fun clickNodeOrParent(node: AccessibilityNodeInfo): Boolean {
        var cur: AccessibilityNodeInfo? = node
        var depth = 0
        while (cur != null && depth < 5) {
            if (cur.isClickable && cur.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
                return true
            }
            cur = cur.parent
            depth++
        }
        // Fallback: dispatch tap directly at node's center if clickable flags are missing
        val rect = Rect()
        node.getBoundsInScreen(rect)
        if (!rect.isEmpty) {
            val path = Path().apply { moveTo(rect.exactCenterX(), rect.exactCenterY()) }
            val gesture = GestureDescription.Builder()
                .addStroke(GestureDescription.StrokeDescription(path, 0L, 45L))
                .build()
            return dispatchGesture(gesture, null, null)
        }
        return false
    }

    private fun clearPendingTask() {
        retryRunnable?.let { handler.removeCallbacks(it) }
        retryRunnable = null
        pendingTask = null
    }

    data class PendingTask(
        val id: Long,
        val type: String,
        val query: String? = null,
        val initialDelayMs: Long = 1200L,
        val expiresAtMs: Long = System.currentTimeMillis() + 15_000L,
        var attemptsLeft: Int = 8,
        val requiresExternalApp: Boolean = true,
    )

    companion object {
        @Volatile
        private var instance: SathiAccessibilityService? = null

        @Volatile
        private var pendingTask: PendingTask? = null

        private var nextTaskId = 1L

        fun isServiceEnabled(context: Context): Boolean {
            if (instance != null) return true
            return try {
                val enabled = Settings.Secure.getString(
                    context.contentResolver,
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
                ) ?: return false
                val expected = ComponentName(context, SathiAccessibilityService::class.java).flattenToString()
                val shortExpected = ComponentName(context, SathiAccessibilityService::class.java).flattenToShortString()
                enabled.split(':').any { it.equals(expected, true) || it.equals(shortExpected, true) }
            } catch (_: Exception) {
                false
            }
        }

        fun queueAction(
            type: String,
            query: String? = null,
            initialDelayMs: Long = 1600L,
            runImmediatelyIfExternal: Boolean = false,
        ): Boolean {
            val svc = instance ?: return false
            val task = PendingTask(
                id = nextTaskId++,
                type = type,
                query = query,
                initialDelayMs = initialDelayMs,
                expiresAtMs = System.currentTimeMillis() + 15_000L,
                attemptsLeft = 8,
                requiresExternalApp = true,
            )
            pendingTask = task
            if (runImmediatelyIfExternal) {
                svc.scheduleAttempt(task, delayMs = initialDelayMs)
            }
            return true
        }

        fun seekVideo(forward: Boolean, seconds: Int): Boolean {
            val svc = instance ?: return false
            return svc.performSeekGesture(forward, seconds)
        }
    }
}
