import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class DeviceActionDraft {
  const DeviceActionDraft({
    required this.type,
    this.target,
    this.app,
    this.hour,
    this.minute,
    this.seconds,
  });

  final String type;
  final String? target;
  final String? app;
  final int? hour;
  final int? minute;
  final int? seconds;

  static DeviceActionDraft? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final type = (raw['type'] as String?)?.trim().toLowerCase() ?? '';
    if (type.isEmpty || type == 'none' || type == 'null') return null;
    return DeviceActionDraft(
      type: type,
      target: (raw['target'] as String?)?.trim(),
      app: (raw['app'] as String?)?.trim(),
      hour: (raw['hour'] as num?)?.toInt(),
      minute: (raw['minute'] as num?)?.toInt(),
      seconds: (raw['seconds'] as num?)?.toInt(),
    );
  }
}

class DeviceActionExecutionResult {
  const DeviceActionExecutionResult({
    required this.ok,
    this.tag,
    this.fallbackNoticeBn,
  });

  final bool ok;
  final String? tag;
  final String? fallbackNoticeBn;
}

class DeviceActionService {
  static const MethodChannel _channel = MethodChannel('com.sathiai.sathi_ai/device');

  static Future<void> setBeepMuted(bool mute) async {
    try {
      await _channel.invokeMethod<bool>('setBeepMuted', {'mute': mute});
    } catch (_) {}
  }

  static Future<Map<String, String?>> consumeSharedContent() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('consumeSharedContent');
      return {
        'text': res?['text'] as String?,
        'imageBase64': res?['imageBase64'] as String?,
      };
    } catch (_) {
      return {'text': null, 'imageBase64': null};
    }
  }

  static void setSharedContentListener(
    void Function(String? text, String? imageBase64) onShared,
  ) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedContent') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        onShared(args?['text'] as String?, args?['imageBase64'] as String?);
      }
    });
  }

  static Future<void> scheduleCareNotifications({
    required bool enable,
    required String userName,
  }) async {
    try {
      await _channel.invokeMethod<bool>('scheduleCareNotifications', {
        'enable': enable,
        'userName': userName,
      });
    } catch (_) {}
  }

  static Future<void> showCareNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _channel.invokeMethod<bool>('showCareNotification', {
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  static Future<String> startAudioRecording() async {
    try {
      return await _channel.invokeMethod<String>('startAudioRecording') ?? 'ERROR';
    } catch (_) {
      return 'ERROR';
    }
  }

  static Future<String?> stopAudioRecording() async {
    try {
      return await _channel.invokeMethod<String?>('stopAudioRecording');
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancelAudioRecording() async {
    try {
      await _channel.invokeMethod<bool>('cancelAudioRecording');
    } catch (_) {}
  }

  static Future<double> getRecordingAmplitude() async {
    try {
      return await _channel.invokeMethod<double>('getRecordingAmplitude') ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  static Future<bool> isAccessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAccessibilitySettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAccessibilitySettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Resolves the top YouTube videoId for a search query so Android can launch
  /// and play that exact video directly via `vnd.youtube:<videoId>`.
  static Future<String?> resolveTopYouTubeVideoId(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://www.youtube.com/results?search_query=${Uri.encodeComponent(clean)}',
      );
      final resp = await http
          .get(
            uri,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
              'Accept-Language': 'en-US,en;q=0.9,bn;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) return null;
      final match = RegExp(r'"videoId"\s*:\s*"([a-zA-Z0-9_-]{11})"').firstMatch(resp.body);
      return match?.group(1);
    } catch (_) {
      return null;
    }
  }

  String _toAsciiDigits(String input) => input
      .replaceAll('০', '0')
      .replaceAll('১', '1')
      .replaceAll('২', '2')
      .replaceAll('৩', '3')
      .replaceAll('৪', '4')
      .replaceAll('৫', '5')
      .replaceAll('৬', '6')
      .replaceAll('৭', '7')
      .replaceAll('৮', '8')
      .replaceAll('৯', '9');

  /// Fast deterministic fallback parser so common Bengali/English phone commands
  /// always execute immediately even if Gemini forgets to emit structured `action`.
  DeviceActionDraft? detectLocalCommand(String message) {
    final raw = message.trim();
    final q = raw.toLowerCase();
    if (q.isEmpty) return null;
    final qAscii = _toAsciiDigits(q);

    // 1. Compound Camera actions (MUST come before generic open_camera / open_app!)
    if (RegExp(r'(stop\s*(video|recording)|ভিডিও\s*(?:রেকর্ড(?:িং)?\s*)?(বন্ধ|থামাও|স্টপ)|রেকর্ড(?:িং)?\s*(বন্ধ|থামাও|স্টপ))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'stop_video');
    }
    if (RegExp(r'((start|record|begin)\s*(a\s*)?video|record\s+recording|ক্যামেরা.*ভিডিও\s*(শুরু|রেকর্ড|চালু)|ভিডিও\s*(রেকর্ডিং\s*)?(শুরু|চালু|করো)|ভিডিও\s*রেকর্ড)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'start_video');
    }
    if (RegExp(r'((take|click|capture|snap)\s*(a\s*)?(photo|picture|pic|selfie)|ক্যামেরা.*(ছবি|ফটো|পিক).*(ক্লিক|তোল|তুল|ক্যাপচার)|ছবি\s*(ক্লিক|তোল|তুলো|তুল)|ফটো\s*(ক্লিক|তোল|তুলো))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'take_photo');
    }

    // 2. Video Seek ±N seconds (EN + BN, supports Bengali digits!)
    final isSeekBack = RegExp(r'(rewind|seek\s*back|skip\s*back|go\s*back|back\s*\d+|পিছ|পেছন|আগের?\s*দিকে|কমাও|কমিয়ে|কম\s*করো)').hasMatch(q);
    final isSeekFwd = RegExp(r'(fast\s*forward|seek\s*forward|skip\s*forward|skip|forward|কাট|সামনে|এগিয়ে|বাড়াও|বাড়িয়ে|বেশি\s*করো)').hasMatch(q);
    final secMatch = RegExp(r'(\d{1,2})\s*(?:sec(?:ond)?s?|s\b|সেকেন্ড|সেকেণ্ড)').firstMatch(qAscii);
    final mentionsVideoOrSeek = secMatch != null ||
        q.contains('video') ||
        q.contains('ভিডিও') ||
        q.contains('rewind') ||
        q.contains('forward') ||
        q.contains('skip');
    if (mentionsVideoOrSeek && (secMatch != null || isSeekBack || isSeekFwd)) {
      final secs = (int.tryParse(secMatch?.group(1) ?? '') ?? 10).clamp(5, 60);
      if (isSeekBack && !isSeekFwd) {
        return DeviceActionDraft(type: 'media_seek_backward', seconds: secs);
      }
      if (isSeekFwd) {
        return DeviceActionDraft(type: 'media_seek_forward', seconds: secs);
      }
    }

    // 3. YouTube Play specific video (EN + BN)
    final ytPlayEn = RegExp(
      r'^(?:open\s+youtube\s+(?:and\s+)?play|play)\s+(.+?)(?:\s+(?:on|in)\s+youtube)?$',
    ).firstMatch(q);
    if (ytPlayEn != null && (q.contains('youtube') || q.contains('video') || q.contains('song') || q.contains('গান') || q.contains('ভিডিও'))) {
      final query = ytPlayEn.group(1)?.replaceAll(RegExp(r'\s*(?:on|in)\s+youtube$', caseSensitive: false), '').trim() ?? '';
      if (query.isNotEmpty) {
        return DeviceActionDraft(type: 'youtube_play', target: query);
      }
    }
    final ytPlayBn = RegExp(
      r'(?:ইউটিউব|youtube)\s*(?:ওপেন\s*করে|খুলে|তে|ে|এ|e)?\s*(.+?)\s*(?:ভিডিও\s*)?(?:প্লে|চালাও|চালু|বাজাও|play)',
    ).firstMatch(q);
    if (ytPlayBn != null) {
      final query = ytPlayBn.group(1)
              ?.replaceAll(RegExp(r'^(একটা|নির্দিষ্ট\s*একটা|এই|ওপেন\s*করে|খুলে|গিয়ে|গিয়ে)\s*'), '')
              .trim() ??
          '';
      if (query.isNotEmpty && !query.contains('সার্চ')) {
        return DeviceActionDraft(type: 'youtube_play', target: query);
      }
    }

    // 4. YouTube search / In-app search bar automation (EN + BN)
    final ytSearchEn = RegExp(r'^(?:search|find)\s+(.+?)\s+(?:on|in)\s+youtube$').firstMatch(q);
    if (ytSearchEn != null) {
      final query = ytSearchEn.group(1)?.trim() ?? '';
      if (query.isNotEmpty) return DeviceActionDraft(type: 'youtube', target: query);
    }
    final ytSearchBn = RegExp(r'(?:ইউটিউব|youtube)\s*(?:ওপেন\s*করে|খুলে|তে|ে|এ|e)?\s*(?:সার্চ\s*বারে\s*(?:গিয়ে|গিয়ে)\s*)?(.+?)\s*(?:সার্চ|খুঁজ|খোজ|search)').firstMatch(q);
    if (ytSearchBn != null) {
      final query = ytSearchBn.group(1)
              ?.replaceAll(RegExp(r'^(গিয়ে|গিয়ে|লিখে|এই)\s*'), '')
              .trim() ??
          '';
      if (query.isNotEmpty) return DeviceActionDraft(type: 'youtube', target: query);
    }

    final appSearchEn = RegExp(r'^(?:search|find)\s+(.+?)\s+(?:on|in)\s+([a-z0-9\s._-]+)$').firstMatch(q);
    if (appSearchEn != null) {
      final query = appSearchEn.group(1)?.trim() ?? '';
      final app = appSearchEn.group(2)?.trim() ?? '';
      if (query.isNotEmpty && app.isNotEmpty) {
        if (app.contains('google') || app == 'web') {
          return DeviceActionDraft(type: 'web_search', target: query);
        }
        return DeviceActionDraft(type: 'search_in_app', target: query, app: app);
      }
    }
    final searchBarBn = RegExp(r'সার্চ\s*বারে\s*(?:গিয়ে|গিয়ে|লিখে)?\s*(.+?)\s*(?:সার্চ|খুঁজ|লিখ|search)').firstMatch(q);
    if (searchBarBn != null) {
      final query = searchBarBn.group(1)
              ?.replaceAll(RegExp(r'^(এই\s*জিনিসটা|জিনিসটা|লিখে|দিয়ে|দিয়ে)\s*'), '')
              .trim() ??
          '';
      if (query.isNotEmpty) return DeviceActionDraft(type: 'search_in_app', target: query);
    }
    final appSearchBn = RegExp(r'(ফেসবুক|whatsapp|হোয়াটসঅ্যাপ|হোয়াটসঅ্যাপ|প্লে\s*স্টোর|play\s*store|ইনস্টাগ্রাম|instagram|ক্রোম|chrome)\s*(?:ওপেন\s*করে|খুলে|তে|ে|এ|e)?\s*(.+?)\s*(?:সার্চ|খুঁজ|search)').firstMatch(q);
    if (appSearchBn != null) {
      final app = appSearchBn.group(1)?.trim() ?? '';
      final query = appSearchBn.group(2)?.trim() ?? '';
      if (query.isNotEmpty) {
        return DeviceActionDraft(type: 'search_in_app', target: query, app: app);
      }
    }

    // 5. Generic device shortcuts
    if (RegExp(r'(open\s+camera|camera\s+open|launch\s+camera|ক্যামেরা\s*খোল|ক্যামেরা\s*ওপেন|ক্যামেরা\s*চালু)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_camera');
    }
    if (RegExp(r'(open\s+gallery|open\s+photos|গ্যালারি\s*খোল|গ্যালারি\s*ওপেন)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_gallery');
    }
    if (RegExp(r'(wifi\s*setting|open\s+wifi|ওয়াইফাই|ওয়াইফাই|ইন্টারনেট\s*সেটিংস)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_wifi');
    }
    if (RegExp(r'(brightness|ব্রাইটনেস|display\s*setting|ডিসপ্লে\s*সেটিংস)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_display');
    }
    if (RegExp(r'(open\s+settings|phone\s+settings|সেটিংস\s*খোল|সেটিংস\s*ওপেন)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_settings');
    }
    if (RegExp(r'(torch\s*on|flashlight\s*on|turn\s*on\s*(the\s*)?(flash|torch|light)|টর্চ\s*(জ্বালাও|অন|চালু)|ফ্ল্যাশ\s*(জ্বালাও|অন|চালু)|লাইট\s*(জ্বালাও|অন))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'torch_on');
    }
    if (RegExp(r'(torch\s*off|flashlight\s*off|turn\s*off\s*(the\s*)?(flash|torch|light)|টর্চ\s*(বন্ধ|অফ)|ফ্ল্যাশ\s*(বন্ধ|অফ)|লাইট\s*(বন্ধ|অফ))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'torch_off');
    }

    // 6. Volume controls (EN + BN, supporting Bengali digits)
    final volPct = RegExp(r'(?:volume|ভলিউম|সাউন্ড)\s*(?:set|to|করো)?\s*(\d{1,3})\s*%?').firstMatch(qAscii);
    if (volPct != null) {
      final p = int.tryParse(volPct.group(1) ?? '');
      if (p != null) {
        return DeviceActionDraft(type: 'volume_set', seconds: p.clamp(0, 100));
      }
    }
    if (RegExp(r'(volume\s*up|increase\s*volume|ভলিউম\s*(বাড়াও|বাড়াও|বেশি)|সাউন্ড\s*(বাড়াও|বাড়াও))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'volume_up');
    }
    if (RegExp(r'(volume\s*down|decrease\s*volume|lower\s*volume|ভলিউম\s*(কমাও|কম)|সাউন্ড\s*(কমাও|কম))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'volume_down');
    }
    if (RegExp(r'(\bunmute\b|আনমিউট|সাউন্ড\s*(চালু|অন))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'volume_unmute');
    }
    if (RegExp(r'(\bmute\b|মিউট|সাউন্ড\s*(বন্ধ|অফ))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'volume_mute');
    }

    // 7. Media controls (EN + BN)
    if (RegExp(r'(pause\s*music|music\s*pause|গান\s*(পজ|থামাও|বন্ধ)|মিউজিক\s*(পজ|থামাও))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'media_pause');
    }
    if (RegExp(r'(play\s*music|resume\s*music|গান\s*(চালাও|প্লে)|মিউজিক\s*(চালাও|প্লে))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'media_play');
    }
    if (RegExp(r'(next\s*(song|track|music)|পরের\s*গান|নেক্সট\s*গান)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'media_next');
    }
    if (RegExp(r'(previous\s*(song|track|music)|prev\s*song|আগের\s*গান)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'media_prev');
    }

    // 8. Common app launches (EN + BN)
    final openEn = RegExp(r'^(?:open|launch|start)\s+([a-z0-9\s._-]+)$').firstMatch(q);
    if (openEn != null) {
      final app = openEn.group(1)?.trim() ?? '';
      if (app.isNotEmpty && app != 'camera' && app != 'gallery' && app != 'settings') {
        return DeviceActionDraft(type: 'open_app', target: app);
      }
    }
    final openBn = RegExp(r'(.+?)\s*(?:খোলো|খোল|ওপেন করো|ওপেন কর|চালু করো)').firstMatch(raw);
    if (openBn != null) {
      final app = openBn.group(1)?.trim() ?? '';
      if (app.isNotEmpty && app.length <= 28) {
        return DeviceActionDraft(type: 'open_app', target: app);
      }
    }

    // Quick dialer detection
    final dialMatch = RegExp(r'(?:call|কল\s*করো?|ডায়াল)\s*([+0-9][0-9\-\s]{5,})').firstMatch(raw);
    if (dialMatch != null) {
      final num = dialMatch.group(1)?.replaceAll(RegExp(r'\s+'), '') ?? '';
      if (num.isNotEmpty) {
        return DeviceActionDraft(type: 'dial', target: num);
      }
    }

    return null;
  }

  Future<DeviceActionExecutionResult> execute(
    DeviceActionDraft action, {
    required Future<void> Function(String query) onWebSearch,
    required Future<void> Function(String query) onYouTubeSearch,
    required Future<void> Function(String query) onMaps,
    required Future<void> Function(String number) onDial,
  }) async {
    try {
      switch (action.type) {
        case 'open_camera':
          final ok = await _channel.invokeMethod<bool>('openCamera') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '📷 Camera Opened' : null,
            fallbackNoticeBn: ok ? null : 'ক্যামেরা অ্যাপ খোলা যায়নি।',
          );
        case 'take_photo':
          final res = await _channel.invokeMethod<String>('takePhoto') ?? 'ERROR';
          return DeviceActionExecutionResult(
            ok: res != 'ERROR',
            tag: res == 'AUTO'
                ? '📸 Photo Clicked'
                : (res == 'OPENED_ONLY' ? '📷 Camera Opened' : null),
            fallbackNoticeBn: res == 'OPENED_ONLY'
                ? 'অটো ছবি ক্লিক করতে SETTING → স্মার্ট অটোমেশন (Accessibility) চালু করুন।'
                : (res == 'ERROR' ? 'ক্যামেরা খোলা যায়নি।' : null),
          );
        case 'start_video':
          final res = await _channel.invokeMethod<String>('startVideo') ?? 'ERROR';
          return DeviceActionExecutionResult(
            ok: res != 'ERROR',
            tag: res == 'AUTO'
                ? '🎥 Recording Started'
                : (res == 'OPENED_ONLY' ? '🎥 Video Camera' : null),
            fallbackNoticeBn: res == 'OPENED_ONLY'
                ? 'ভিডিও ক্যামেরা খুলে দিয়েছি! অটো রেকর্ড শুরু করতে SETTING → স্মার্ট অটোমেশন চালু করুন।'
                : (res == 'ERROR' ? 'ভিডিও ক্যামেরা খোলা যায়নি।' : null),
          );
        case 'stop_video':
          final ok = await _channel.invokeMethod<bool>('stopVideo') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '⏹️ Recording Stopped' : null,
            fallbackNoticeBn: ok
                ? null
                : 'ভিডিও অটো বন্ধ করতে SETTING → স্মার্ট অটোমেশন (Accessibility) চালু করুন।',
          );
        case 'media_seek_forward':
        case 'media_seek_backward':
          final forward = action.type == 'media_seek_forward';
          final secs = (action.seconds ?? 10).clamp(5, 60);
          final res = await _channel.invokeMethod<String>('seekMedia', {
                'forward': forward,
                'seconds': secs,
              }) ??
              'ERROR';
          return DeviceActionExecutionResult(
            ok: res != 'ERROR',
            tag: res != 'ERROR'
                ? (forward ? '⏩ +${secs}s' : '⏪ -${secs}s')
                : null,
            fallbackNoticeBn: res == 'MEDIA_KEY'
                ? 'YouTube-এ ঠিক ±১০ সেকেন্ড কাটতে SETTING → স্মার্ট অটোমেশন চালু করুন।'
                : null,
          );
        case 'youtube_play':
          final q = action.target ?? '';
          if (q.isEmpty) return const DeviceActionExecutionResult(ok: false);
          final videoId = await resolveTopYouTubeVideoId(q);
          final res = await _channel.invokeMethod<String>('playYouTubeVideo', {
                'videoId': videoId ?? '',
                'query': q,
              }) ??
              'ERROR';
          if (res == 'ERROR') {
            await onYouTubeSearch(q);
            return const DeviceActionExecutionResult(ok: true, tag: '▶️ YouTube Search');
          }
          return DeviceActionExecutionResult(
            ok: true,
            tag: res == 'PLAYED'
                ? '▶️ Playing on YouTube'
                : (res == 'AUTO_CLICK' ? '▶️ Opening Video...' : '▶️ YouTube Search'),
          );
        case 'search_in_app':
          final q = action.target ?? '';
          if (q.isEmpty) return const DeviceActionExecutionResult(ok: false);
          final app = action.app ?? '';
          final res = await _channel.invokeMethod<String>('searchInApp', {
                'query': q,
                'app': app,
              }) ??
              'ERROR';
          if (res == 'NEED_ACCESSIBILITY') {
            return const DeviceActionExecutionResult(
              ok: false,
              fallbackNoticeBn:
                  'অন্য অ্যাপের সার্চ বারে অটো লিখতে SETTING → স্মার্ট অটোমেশন (Accessibility) চালু করুন।',
            );
          }
          return DeviceActionExecutionResult(
            ok: res != 'ERROR',
            tag: res != 'ERROR' ? '🔎 Searched: $q' : null,
            fallbackNoticeBn: res == 'ERROR' ? 'সার্চ করা যায়নি।' : null,
          );
        case 'open_gallery':
          final ok = await _channel.invokeMethod<bool>('openGallery') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '🖼️ Gallery Opened' : null,
          );
        case 'open_settings':
          final ok = await _channel.invokeMethod<bool>('openSettings') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '⚙️ Settings Opened' : null,
          );
        case 'open_display':
          final ok = await _channel.invokeMethod<bool>('openDisplaySettings') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '☀️ Display Settings' : null,
          );
        case 'open_wifi':
          final ok = await _channel.invokeMethod<bool>('openWifiSettings') ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '📶 Internet Panel' : null,
          );
        case 'torch_on':
          final ok = await _channel.invokeMethod<bool>('setTorch', {'enable': true}) ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '🔦 Torch ON' : null,
            fallbackNoticeBn: ok ? null : 'এই ফোনে ফ্ল্যাশলাইট চালু করা যায়নি।',
          );
        case 'torch_off':
          final ok = await _channel.invokeMethod<bool>('setTorch', {'enable': false}) ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '🔦 Torch OFF' : null,
          );
        case 'volume_up':
          final ok = await _channel.invokeMethod<bool>('adjustVolume', {'mode': 'up'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '🔊 Volume Up' : null);
        case 'volume_down':
          final ok = await _channel.invokeMethod<bool>('adjustVolume', {'mode': 'down'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '🔉 Volume Down' : null);
        case 'volume_mute':
          final ok = await _channel.invokeMethod<bool>('adjustVolume', {'mode': 'mute'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '🔇 Muted' : null);
        case 'volume_unmute':
          final ok = await _channel.invokeMethod<bool>('adjustVolume', {'mode': 'unmute'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '🔊 Unmuted' : null);
        case 'volume_set':
          final p = (action.seconds ?? 50).clamp(0, 100);
          final ok = await _channel.invokeMethod<bool>('adjustVolume', {'mode': 'set', 'percent': p}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '🔊 Volume $p%' : null);
        case 'media_pause':
          final ok = await _channel.invokeMethod<bool>('mediaControl', {'command': 'pause'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '⏸️ Paused' : null);
        case 'media_play':
          final ok = await _channel.invokeMethod<bool>('mediaControl', {'command': 'play'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '▶️ Playing' : null);
        case 'media_next':
          final ok = await _channel.invokeMethod<bool>('mediaControl', {'command': 'next'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '⏭️ Next Track' : null);
        case 'media_prev':
          final ok = await _channel.invokeMethod<bool>('mediaControl', {'command': 'prev'}) ?? false;
          return DeviceActionExecutionResult(ok: ok, tag: ok ? '⏮️ Prev Track' : null);
        case 'set_alarm':
          final hour = (action.hour ?? 7).clamp(0, 23);
          final minute = (action.minute ?? 0).clamp(0, 59);
          final ok = await _channel.invokeMethod<bool>('setAlarm', {
                'hour': hour,
                'minute': minute,
                'label': (action.target?.isNotEmpty == true) ? action.target : 'Sathi AI Alarm',
              }) ??
              false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '⏰ Alarm ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}' : null,
          );
        case 'set_timer':
          final secs = (action.seconds ?? 60).clamp(1, 86400);
          final ok = await _channel.invokeMethod<bool>('setTimer', {
                'seconds': secs,
                'label': (action.target?.isNotEmpty == true) ? action.target : 'Sathi AI Timer',
              }) ??
              false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '⏱️ Timer ${secs}s' : null,
          );
        case 'open_app':
          final target = action.target ?? '';
          if (target.isEmpty) return const DeviceActionExecutionResult(ok: false);
          final ok = await _channel.invokeMethod<bool>('openApp', {'query': target}) ?? false;
          return DeviceActionExecutionResult(
            ok: ok,
            tag: ok ? '🚀 Opened $target' : null,
            fallbackNoticeBn: ok ? null : '"$target" অ্যাপটি ফোনে খুঁজে পাওয়া যায়নি।',
          );
        case 'dial':
          final num = action.target ?? '';
          if (num.isEmpty) return const DeviceActionExecutionResult(ok: false);
          await onDial(num);
          return DeviceActionExecutionResult(ok: true, tag: '📞 Dialing $num');
        case 'maps':
          final q = action.target ?? '';
          if (q.isEmpty) return const DeviceActionExecutionResult(ok: false);
          await onMaps(q);
          return const DeviceActionExecutionResult(ok: true, tag: '🗺️ Maps Opened');
        case 'youtube':
          final q = action.target ?? '';
          if (q.isEmpty) return const DeviceActionExecutionResult(ok: false);
          final nativeOk = await _channel.invokeMethod<bool>('openYouTubeSearch', {'query': q}) ?? false;
          if (!nativeOk) await onYouTubeSearch(q);
          return const DeviceActionExecutionResult(ok: true, tag: '▶️ YouTube Search');
        case 'web_search':
          final q = action.target ?? '';
          if (q.isEmpty) return const DeviceActionExecutionResult(ok: false);
          await onWebSearch(q);
          return const DeviceActionExecutionResult(ok: true, tag: '🔍 Web Search');
        default:
          return const DeviceActionExecutionResult(ok: false);
      }
    } catch (_) {
      return const DeviceActionExecutionResult(
        ok: false,
        fallbackNoticeBn: 'ডিভাইস অ্যাকশনটি চালানো যায়নি।',
      );
    }
  }
}
