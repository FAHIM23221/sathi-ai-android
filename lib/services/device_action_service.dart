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
    if (RegExp(r'(open\s+settings|phone\s+settings|সেটিংস\s*খোল|সেটিংস\s*ওপেন)').hasMatch(q)) {
      return const DeviceActionDraft(type: 'open_settings');
    }
    if (RegExp(r'(torch\s*on|flashlight\s*on|turn\s*on\s*(the\s*)?(flash|torch|light)|টর্চ\s*(জ্বালাও|অন|চালু)|ফ্ল্যাশ\s*(জ্বালাও|অন|চালু)|লাইট\s*(জ্বালাও|অন))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'torch_on');
    }
    if (RegExp(r'(torch\s*off|flashlight\s*off|turn\s*off\s*(the\s*)?(flash|torch|light)|টর্চ\s*(বন্ধ|অফ)|ফ্ল্যাশ\s*(বন্ধ|অফ)|লাইট\s*(বন্ধ|অফ))').hasMatch(q)) {
      return const DeviceActionDraft(type: 'torch_off');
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
