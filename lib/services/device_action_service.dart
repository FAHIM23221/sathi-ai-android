import 'package:flutter/services.dart';

class DeviceActionDraft {
  const DeviceActionDraft({
    required this.type,
    this.target,
    this.hour,
    this.minute,
    this.seconds,
  });

  final String type;
  final String? target;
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

  /// Fast deterministic fallback parser so common Bengali/English phone commands
  /// always execute immediately even if Gemini forgets to emit structured `action`.
  DeviceActionDraft? detectLocalCommand(String message) {
    final raw = message.trim();
    final q = raw.toLowerCase();
    if (q.isEmpty) return null;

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

    // Volume controls (EN + BN, supporting Bengali digits)
    final qAsciiDigits = q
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
    final volPct = RegExp(r'(?:volume|ভলিউম|সাউন্ড)\s*(?:set|to|করো)?\s*(\d{1,3})\s*%?').firstMatch(qAsciiDigits);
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

    // Media controls (EN + BN)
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

    // Common app launches (EN + BN)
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
          await onYouTubeSearch(q);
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
