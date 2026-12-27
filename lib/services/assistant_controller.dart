import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import 'awareness_service.dart';
import 'briefing_service.dart';
import 'cloud_sync_service.dart';
import 'device_action_service.dart';
import 'gemini_service.dart';
import 'routine_service.dart';
import 'storage_service.dart';
import 'voice_service.dart';

class AssistantController extends ChangeNotifier {
  AssistantController() {
    _voice.onSpeakingChanged = (speaking) {
      isSpeaking = speaking;
      if (speaking) {
        _restartMicTimer?.cancel();
        mood = AssistantMood.speaking;
        soundLevel = 0.65;
      } else {
        if (!isThinking) {
          mood = _baseMood;
          soundLevel = 0.0;
        }
        if (settings.alwaysOnMic &&
            _isAppForeground &&
            !_micPausedByUser &&
            !isThinking &&
            !_voice.isSpeechLocked) {
          // Give Bluetooth earbuds/audio focus 800ms to cleanly settle back
          _scheduleAlwaysOnRestart(delayMs: 850);
        }
      }
      notifyListeners();
    };
    _voice.onListeningChanged = (listening) {
      isListening = listening;
      if (!listening && !isSpeaking && !isThinking) {
        mood = _baseMood;
        soundLevel = 0.0;
      }
      notifyListeners();
    };
    _voice.onSoundLevel = (lvl) {
      soundLevel = lvl;
      if (isListening && !isSpeaking && !isThinking && (liveTranscript.isNotEmpty || lvl > 0.25)) {
        mood = AssistantMood.listening;
      }
      notifyListeners();
    };
    _voice.onListenEnded = () {
      // Flush any partial transcript Android failed to mark as isFinal!
      final pending = liveTranscript.trim();
      if (pending.isNotEmpty && !_submittingVoice && !isThinking) {
        _submitVoiceTranscript(pending);
        return;
      }
      if (settings.alwaysOnMic &&
          _isAppForeground &&
          !_micPausedByUser &&
          !isSpeaking &&
          !isThinking &&
          !_voice.isSpeechLocked) {
        _scheduleAlwaysOnRestart(delayMs: 2200);
      }
    };
    _voice.onListenError = (code) {
      // Flush any captured text before handling the error
      final pending = liveTranscript.trim();
      if (pending.isNotEmpty && !_submittingVoice && !isThinking) {
        _submitVoiceTranscript(pending);
        return;
      }
      final lower = code.toLowerCase();
      if (lower.contains('permission')) {
        _micPausedByUser = true;
        _restartMicTimer?.cancel();
        statusBanner = 'মাইক্রোফোন পারমিশন দিন (Settings → Apps → Sathi AI → Permissions)।';
        notifyListeners();
        return;
      }
      if (lower.contains('no_match') || lower.contains('timeout')) {
        if (settings.alwaysOnMic &&
            _isAppForeground &&
            !_micPausedByUser &&
            !isSpeaking &&
            !isThinking &&
            !_voice.isSpeechLocked) {
          _scheduleAlwaysOnRestart(delayMs: 2400);
        }
        return;
      }
      _consecutiveMicFailures++;
      if (lower.contains('language')) {
        statusBanner = 'ফোনে "$localeLabel" ভয়েস প্যাক পাওয়া যায়নি—SETTING থেকে bn_IN বা en_US দিয়ে দেখুন।';
        _micPausedByUser = true;
        notifyListeners();
        return;
      }
      if (_consecutiveMicFailures >= 2) {
        _micPausedByUser = true;
        _restartMicTimer?.cancel();
        statusBanner = 'ভয়েস রিকগনিশন ব্যস্ত ($code)। মাইক বাটনে ট্যাপ করে আবার বলুন।';
        notifyListeners();
      } else if (settings.alwaysOnMic && _isAppForeground && !_micPausedByUser) {
        _scheduleAlwaysOnRestart(delayMs: 3200);
      }
    };
  }

  Timer? _restartMicTimer;
  Timer? _silenceSendTimer;
  Timer? _ampTimer;
  bool _recordingNativeAudio = false;
  bool _submittingVoice = false;
  bool _isAppForeground = true;
  bool _micPausedByUser = false;
  bool _disposed = false;
  int _consecutiveMicFailures = 0;

  bool get isRecordingNativeAudio => _recordingNativeAudio;
  String get localeLabel => settings.voiceLocale;

  bool get isAlwaysOnLiveActive =>
      settings.alwaysOnMic && _isAppForeground && !_micPausedByUser;

  final StorageService _storage = StorageService();
  final AwarenessService _awareness = AwarenessService();
  final BriefingService _briefingService = BriefingService();
  final VoiceService _voice = VoiceService();
  final GeminiService _gemini = GeminiService();
  final CloudSyncService _cloud = CloudSyncService();
  final DeviceActionService _actions = DeviceActionService();
  final ImagePicker _picker = ImagePicker();

  bool initialized = false;
  bool isThinking = false;
  bool isListening = false;
  bool isSpeaking = false;
  bool isSyncing = false;
  bool loadingBriefing = false;
  bool isUnlocked = true;
  double soundLevel = 0.0;
  String liveTranscript = '';
  String? statusBanner;

  String geminiApiKey = '';
  String appPin = '';
  AppSettings settings = const AppSettings();
  DailyBriefingData? briefing;
  List<CharacterPersona> customCharacters = [];
  List<ChatMessage> messages = [];
  List<MemoryItem> memories = [];
  List<TaskItem> tasks = [];
  List<ExpenseItem> expenses = [];
  List<MoodLogEntry> moodLogs = [];
  DeviceAwarenessSnapshot awareness = DeviceAwarenessSnapshot(
    batteryLevel: -1,
    isCharging: false,
    timeLabelBn: '',
    periodBn: 'দিন',
    now: DateTime.now(),
  );

  AssistantMood _baseMood = AssistantMood.calm;
  AssistantMood mood = AssistantMood.calm;

  String? pendingImageBase64;
  String? pendingImageName;

  List<CharacterPersona> get allCharacters => [
        ...CharacterPersona.defaults,
        ...customCharacters,
      ];

  CharacterPersona get activeCharacter {
    return allCharacters.firstWhere(
      (c) => c.id == settings.selectedCharacterId,
      orElse: () => CharacterPersona.defaults.first,
    );
  }

  int get pendingTaskCount => tasks.where((t) => !t.isDone).length;
  bool get hasGeminiKey => geminiApiKey.trim().isNotEmpty;

  double get todayExpenseTotal {
    final now = DateTime.now();
    return expenses
        .where((e) =>
            !e.isIncome &&
            e.createdAt.year == now.year &&
            e.createdAt.month == now.month &&
            e.createdAt.day == now.day)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  double get monthExpenseTotal {
    final now = DateTime.now();
    return expenses
        .where((e) =>
            !e.isIncome &&
            e.createdAt.year == now.year &&
            e.createdAt.month == now.month)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  double get monthIncomeTotal {
    final now = DateTime.now();
    return expenses
        .where((e) =>
            e.isIncome &&
            e.createdAt.year == now.year &&
            e.createdAt.month == now.month)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  Future<void> init() async {
    settings = await _storage.loadSettings();
    geminiApiKey = await _storage.loadGeminiApiKey();
    appPin = await _storage.loadAppPin();
    isUnlocked = !(settings.pinLockEnabled && appPin.isNotEmpty);
    customCharacters = await _storage.loadCustomCharacters();
    memories = await _storage.loadMemories();
    tasks = await _storage.loadTasks();
    expenses = await _storage.loadExpenses();
    messages = await _storage.loadMessages();
    moodLogs = await _storage.loadMoodLogs();
    await refreshAwareness();
    await _voice.initTts();

    if (messages.isEmpty) {
      final greeting = _awareness.buildProactiveMessage(
            awareness,
            settings.userName,
            pendingTaskCount,
          ) ??
          activeCharacter.greetingBn;
      messages.add(ChatMessage(
        id: _newId(),
        isUser: false,
        text: greeting,
        timestamp: DateTime.now(),
        mood: awareness.isLowBattery ? AssistantMood.worried : AssistantMood.caring,
      ));
      await _storage.saveMessages(messages);
    }

    if (settings.proactiveAwareness && awareness.isLowBattery) {
      _baseMood = AssistantMood.worried;
      mood = AssistantMood.worried;
    }

    // Listen for Share-to-Sathi intents (text/images from other apps)
    DeviceActionService.setSharedContentListener(_handleSharedPayload);
    final initialShared = await DeviceActionService.consumeSharedContent();
    if (initialShared['text'] != null || initialShared['imageBase64'] != null) {
      _handleSharedPayload(initialShared['text'], initialShared['imageBase64']);
    }

    // Schedule daily morning/late-night care notifications
    if (settings.careNotificationsEnabled) {
      DeviceActionService.scheduleCareNotifications(
        enable: true,
        userName: settings.userName,
      );
    }

    initialized = true;
    notifyListeners();

    // Fetch live BD weather & prayer times in background without blocking splash
    refreshBriefing();

    if (isUnlocked && settings.alwaysOnMic && _isAppForeground && !_micPausedByUser) {
      _scheduleAlwaysOnRestart(delayMs: 650);
    }
  }

  void _handleSharedPayload(String? sharedText, String? sharedImageBase64) {
    if (sharedImageBase64 != null && sharedImageBase64.isNotEmpty) {
      pendingImageBase64 = sharedImageBase64;
      pendingImageName = 'shared_image.jpg';
      statusBanner = 'শেয়ার করা ছবি যুক্ত হয়েছে—প্রশ্ন লিখে পাঠান!';
      notifyListeners();
    } else if (sharedText != null && sharedText.trim().isNotEmpty) {
      sendMessage('এই শেয়ার করা লেখাটা দেখে বাংলায় সহজ করে বলো:\n${sharedText.trim()}');
    }
  }

  Future<void> refreshBriefing() async {
    loadingBriefing = true;
    notifyListeners();
    briefing = await _briefingService.fetch(settings.cityEn);
    loadingBriefing = false;
    notifyListeners();
  }

  Future<void> runRoutine(RoutineId id) async {
    switch (id) {
      case RoutineId.goodMorning:
        await refreshBriefing();
        final data = briefing;
        final text = data != null
            ? data.toSpokenSummaryBn(settings.userName, pendingTaskCount)
            : 'সুপ্রভাত ${settings.userName}! আজকের জন্য তোমার $pendingTaskCount টা কাজ পেন্ডিং আছে। দারুণ একটি দিন হোক!';
        _appendAssistantMessage(text, AssistantMood.happy, skillTag: '☀️ Good Morning');
        if (settings.autoSpeak) {
          await _speakWithCurrentVoice(text, AssistantMood.happy);
        }
        break;
      case RoutineId.goodNight:
        await _actions.execute(
          const DeviceActionDraft(type: 'torch_off'),
          onWebSearch: openWebSearch,
          onYouTubeSearch: openYouTubeSearch,
          onMaps: openMaps,
          onDial: openDialer,
        );
        await _actions.execute(
          const DeviceActionDraft(
            type: 'set_alarm',
            target: 'সকালের ঘুম ভাঙার অ্যালার্ম',
            hour: 6,
            minute: 30,
          ),
          onWebSearch: openWebSearch,
          onYouTubeSearch: openYouTubeSearch,
          onMaps: openMaps,
          onDial: openDialer,
        );
        final text =
            'শুভ রাত্রি ${settings.userName}! টর্চ বন্ধ করে সকাল ৬:৩০ এর অ্যালার্ম সেট করে দিয়েছি। নিশ্চিন্তে ঘুমাও।';
        _appendAssistantMessage(text, AssistantMood.caring, skillTag: '🌙 Good Night');
        if (settings.autoSpeak) {
          await _speakWithCurrentVoice(text, AssistantMood.caring);
        }
        break;
      case RoutineId.studyFocus:
        await _actions.execute(
          const DeviceActionDraft(
            type: 'set_timer',
            target: 'Focus Pomodoro (25 min)',
            seconds: 1500,
          ),
          onWebSearch: openWebSearch,
          onYouTubeSearch: openYouTubeSearch,
          onMaps: openMaps,
          onDial: openDialer,
        );
        final text =
            'দারুণ ${settings.userName}! ২৫ মিনিটের Focus টাইমার চালু করে দিলাম। মন দিয়ে কাজটা শেষ করো, আমি আছি।';
        _appendAssistantMessage(text, AssistantMood.happy, skillTag: '📚 Focus 25m');
        if (settings.autoSpeak) {
          await _speakWithCurrentVoice(text, AssistantMood.happy);
        }
        break;
      case RoutineId.emergencyTorch:
        await _actions.execute(
          const DeviceActionDraft(type: 'torch_on'),
          onWebSearch: openWebSearch,
          onYouTubeSearch: openYouTubeSearch,
          onMaps: openMaps,
          onDial: openDialer,
        );
        final text = 'টর্চ জ্বালিয়ে দিয়েছি ${settings.userName}! কোনো দরকার হলে বলো।';
        _appendAssistantMessage(text, AssistantMood.worried, skillTag: '🔦 Flash Alert');
        if (settings.autoSpeak) {
          await _speakWithCurrentVoice(text, AssistantMood.worried);
        }
        break;
    }
  }

  Future<void> sendTestCareNotification() async {
    await DeviceActionService.showCareNotification(
      title: 'সাথী AI • খোঁজ নিতে এলাম 💙',
      body: '${settings.userName}, কেমন আছো? এখন তোমার $pendingTaskCount টা কাজ পেন্ডিং আছে।',
    );
  }

  bool unlockWithPin(String pin) {
    if (pin.trim() == appPin.trim()) {
      isUnlocked = true;
      notifyListeners();
      if (settings.alwaysOnMic && _isAppForeground && !_micPausedByUser) {
        _scheduleAlwaysOnRestart(delayMs: 500);
      }
      return true;
    }
    return false;
  }

  Future<void> configurePin({required bool enabled, String? newPin}) async {
    if (newPin != null && newPin.trim().length == 4) {
      appPin = newPin.trim();
      await _storage.saveAppPin(appPin);
    }
    settings = settings.copyWith(pinLockEnabled: enabled && appPin.length == 4);
    await _storage.saveSettings(settings);
    isUnlocked = true;
    notifyListeners();
  }

  String exportBackupJson() {
    return jsonEncode({
      'app': 'Sathi AI',
      'version': '1.7.0',
      'exportedAt': DateTime.now().toIso8601String(),
      'memories': memories.map((m) => m.toJson()).toList(),
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'customCharacters': customCharacters.map((c) => c.toJson()).toList(),
      'moodLogs': moodLogs.map((l) => l.toJson()).toList(),
    });
  }

  Future<String> importBackupJson(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson.trim()) as Map<String, dynamic>;
      if (decoded['memories'] is List) {
        memories = (decoded['memories'] as List)
            .whereType<Map<String, dynamic>>()
            .map(MemoryItem.fromJson)
            .toList();
        await _storage.saveMemories(memories);
      }
      if (decoded['tasks'] is List) {
        tasks = (decoded['tasks'] as List)
            .whereType<Map<String, dynamic>>()
            .map(TaskItem.fromJson)
            .toList();
        await _storage.saveTasks(tasks);
      }
      if (decoded['expenses'] is List) {
        expenses = (decoded['expenses'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ExpenseItem.fromJson)
            .toList();
        await _storage.saveExpenses(expenses);
      }
      if (decoded['customCharacters'] is List) {
        customCharacters = (decoded['customCharacters'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CharacterPersona.fromJson)
            .toList();
        await _storage.saveCustomCharacters(customCharacters);
      }
      if (decoded['moodLogs'] is List) {
        moodLogs = (decoded['moodLogs'] as List)
            .whereType<Map<String, dynamic>>()
            .map(MoodLogEntry.fromJson)
            .toList();
        await _storage.saveMoodLogs(moodLogs);
      }
      notifyListeners();
      return 'ব্যাকআপ সফলভাবে রিস্টোর হয়েছে!';
    } catch (_) {
      return 'ভুল JSON ফরম্যাট—দয়া করে সঠিক ব্যাকআপ টেক্সট পেস্ট করুন।';
    }
  }

  Future<void> setAppForeground(bool isForeground) async {
    _isAppForeground = isForeground;
    if (!isForeground) {
      _restartMicTimer?.cancel();
      _ampTimer?.cancel();
      if (_recordingNativeAudio) {
        _recordingNativeAudio = false;
        isListening = false;
        liveTranscript = '';
        await DeviceActionService.cancelAudioRecording();
      }
      await _voice.stopListening(unmuteBeep: true);
    } else if (initialized && settings.alwaysOnMic && !_micPausedByUser && !isSpeaking && !isThinking) {
      _scheduleAlwaysOnRestart(delayMs: 500);
    }
    notifyListeners();
  }

  Future<void> setAlwaysOnMic(bool enabled) async {
    settings = settings.copyWith(alwaysOnMic: enabled);
    await _storage.saveSettings(settings);
    _micPausedByUser = !enabled;
    _consecutiveMicFailures = 0;
    if (enabled) {
      if (_isAppForeground && !isSpeaking && !isThinking) {
        _scheduleAlwaysOnRestart(delayMs: 250);
      }
    } else {
      _restartMicTimer?.cancel();
      await _voice.stopListening(unmuteBeep: true);
    }
    notifyListeners();
  }

  void _scheduleAlwaysOnRestart({int delayMs = 1000}) {
    if (_disposed || !settings.alwaysOnMic || !_isAppForeground || _micPausedByUser) return;
    if (isSpeaking || isThinking || _voice.isSpeechLocked) return;
    _restartMicTimer?.cancel();
    final backoff = _consecutiveMicFailures >= 3 ? 2500 : delayMs;
    _restartMicTimer = Timer(Duration(milliseconds: backoff), () {
      if (_disposed || !settings.alwaysOnMic || !_isAppForeground || _micPausedByUser) return;
      if (isSpeaking || isThinking || _voice.isSpeechLocked || _voice.isSpeechActive) return;
      _startSilentListening(fromAutoLoop: true);
    });
  }

  Future<void> _submitVoiceTranscript(String rawText) async {
    final finalText = rawText.trim();
    if (finalText.isEmpty || _submittingVoice) return;
    _submittingVoice = true;
    _silenceSendTimer?.cancel();
    _restartMicTimer?.cancel();
    liveTranscript = '';
    notifyListeners();
    try {
      await _voice.stopListening(unmuteBeep: !settings.alwaysOnMic);
      await sendMessage(finalText);
    } finally {
      _submittingVoice = false;
    }
  }

  Future<void> submitPendingTranscriptNow() async {
    final pending = liveTranscript.trim();
    if (pending.isNotEmpty) {
      await _submitVoiceTranscript(pending);
    }
  }

  Future<void> _startSilentListening({bool fromAutoLoop = false}) async {
    if (fromAutoLoop && (isSpeaking || isThinking || _voice.isSpeechLocked || _submittingVoice)) {
      return;
    }
    if (!fromAutoLoop) {
      await _voice.stopSpeaking();
    }
    // Preserve any pending transcript only if we are manually starting fresh
    liveTranscript = '';
    _silenceSendTimer?.cancel();
    final ok = await _voice.startListening(
      locale: settings.voiceLocale,
      muteBeep: settings.alwaysOnMic,
      onResult: (words, isFinal) async {
        _consecutiveMicFailures = 0;
        final cleaned = words.trim();
        if (cleaned.isEmpty) return;
        liveTranscript = cleaned;
        notifyListeners();
        _silenceSendTimer?.cancel();
        if (isFinal) {
          await _submitVoiceTranscript(cleaned);
        } else {
          // Many Android bn_BD recognizers never emit isFinal=true — auto-send after 1.6s pause!
          _silenceSendTimer = Timer(const Duration(milliseconds: 1600), () {
            if (!_disposed && !_submittingVoice && liveTranscript.trim().isNotEmpty) {
              _submitVoiceTranscript(liveTranscript);
            }
          });
        }
      },
    );
    if (!ok) {
      _consecutiveMicFailures++;
      if (!fromAutoLoop || _consecutiveMicFailures == 1) {
        statusBanner = 'মাইক্রোফোন পারমিশন বা স্পিচ রিকগনিশন পাওয়া যায়নি।';
        notifyListeners();
      }
      if (settings.alwaysOnMic && _consecutiveMicFailures < 3 && _isAppForeground && !_micPausedByUser) {
        _scheduleAlwaysOnRestart(delayMs: 2500);
      }
    } else {
      _consecutiveMicFailures = 0;
    }
  }

  Future<void> refreshAwareness() async {
    awareness = await _awareness.capture();
    notifyListeners();
  }

  Future<void> triggerProactiveCheckIn() async {
    await refreshAwareness();
    final msg = _awareness.buildProactiveMessage(
      awareness,
      settings.userName,
      pendingTaskCount,
    );
    final text = msg ??
        '${settings.userName}, এখন ${awareness.periodBn} (${awareness.timeLabelBn})${awareness.batteryLevel >= 0 ? ", ব্যাটারি ${awareness.batteryLevel}%" : ""}। সব ঠিকঠাক চলছে তো?';
    final checkMood = awareness.isLowBattery
        ? AssistantMood.worried
        : (awareness.isLateNight ? AssistantMood.caring : AssistantMood.happy);
    _appendAssistantMessage(text, checkMood, skillTag: 'Awareness');
    if (settings.autoSpeak) {
      await _speakWithCurrentVoice(text, checkMood);
    }
  }

  Future<void> toggleListening() async {
    _silenceSendTimer?.cancel();

    // If currently recording native audio, stop and send to Gemini directly!
    if (_recordingNativeAudio) {
      _ampTimer?.cancel();
      _recordingNativeAudio = false;
      isListening = false;
      liveTranscript = '';
      soundLevel = 0.0;
      notifyListeners();
      final b64 = await DeviceActionService.stopAudioRecording();
      if (b64 != null && b64.isNotEmpty) {
        await sendMessage('', audioBase64: b64);
      } else {
        mood = _baseMood;
        statusBanner = 'ভয়েসটা ঠিকমতো শোনা যায়নি—আরেকটু কাছ থেকে বলে দেখো।';
        notifyListeners();
      }
      return;
    }

    // Native AI Audio Mic (bypasses Android SpeechRecognizer beep/blink/bn_BD bugs!)
    if (settings.useNativeAudioMic && hasGeminiKey && !isListening) {
      _micPausedByUser = true;
      _restartMicTimer?.cancel();
      await _voice.stopListening(unmuteBeep: true);
      await _voice.stopSpeaking();
      statusBanner = null;
      final res = await DeviceActionService.startAudioRecording();
      if (res == 'NEED_PERMISSION') {
        statusBanner = 'মাইক্রোফোন পারমিশন Allow করে আবার ট্যাপ করুন।';
        notifyListeners();
        return;
      }
      if (res != 'OK') {
        statusBanner = 'মাইক চালু করা যায়নি ($res)। আবার চেষ্টা করুন।';
        notifyListeners();
        return;
      }
      _recordingNativeAudio = true;
      isListening = true;
      mood = AssistantMood.listening;
      liveTranscript = 'শুনছি... কথা শেষে আবার ট্যাপ করুন';
      soundLevel = 0.25;
      notifyListeners();
      _ampTimer?.cancel();
      _ampTimer = Timer.periodic(const Duration(milliseconds: 120), (_) async {
        if (!_recordingNativeAudio || _disposed) {
          _ampTimer?.cancel();
          return;
        }
        final amp = await DeviceActionService.getRecordingAmplitude();
        if (_recordingNativeAudio && !_disposed) {
          soundLevel = amp < 0.15 ? 0.15 : amp;
          notifyListeners();
        }
      });
      return;
    }

    if (isListening || (settings.alwaysOnMic && !_micPausedByUser)) {
      _micPausedByUser = true;
      _restartMicTimer?.cancel();
      final pending = liveTranscript.trim();
      liveTranscript = '';
      await _voice.stopListening(unmuteBeep: true);
      if (pending.isNotEmpty) {
        await sendMessage(pending);
      }
      notifyListeners();
      return;
    }

    _micPausedByUser = false;
    _consecutiveMicFailures = 0;
    statusBanner = null;
    await _startSilentListening(fromAutoLoop: false);
    notifyListeners();
  }

  Future<void> stopSpeaking() => _voice.stopSpeaking();

  Future<void> pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 78,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      pendingImageBase64 = base64Encode(bytes);
      pendingImageName = file.name;
      statusBanner = 'ছবি যুক্ত হয়েছে: ${file.name}';
      notifyListeners();
    } catch (_) {
      statusBanner = 'ছবি নেওয়া যায়নি—ক্যামেরা পারমিশন চেক করুন।';
      notifyListeners();
    }
  }

  void clearPendingImage() {
    pendingImageBase64 = null;
    pendingImageName = null;
    notifyListeners();
  }

  Future<void> sendMessage(String rawText, {String? audioBase64}) async {
    final text = rawText.trim();
    final image = pendingImageBase64;
    final hasAudio = audioBase64 != null && audioBase64.isNotEmpty;
    if (text.isEmpty && (image == null || image.isEmpty) && !hasAudio) return;

    // Trigger multi-action smart routines instantly on voice/text match
    if ((image == null || image.isEmpty) && !hasAudio) {
      final matchedRoutine = SmartRoutine.detectFromText(text);
      if (matchedRoutine != null) {
        messages.add(ChatMessage(
          id: _newId(),
          isUser: true,
          text: text,
          timestamp: DateTime.now(),
        ));
        await _storage.saveMessages(messages);
        await runRoutine(matchedRoutine);
        return;
      }
    }

    _restartMicTimer?.cancel();
    await _voice.stopListening(unmuteBeep: false);
    await _voice.stopSpeaking();
    await refreshAwareness();

    final userMsgId = _newId();
    final displayText = text.isNotEmpty
        ? text
        : (hasAudio ? '🎙️ ভয়েস মেসেজ...' : '📷 ছবি পাঠিয়েছি—এতে কী আছে?');
    messages.add(ChatMessage(
      id: userMsgId,
      isUser: true,
      text: displayText,
      timestamp: DateTime.now(),
      imageBase64: image,
    ));
    pendingImageBase64 = null;
    pendingImageName = null;
    statusBanner = null;
    isThinking = true;
    mood = AssistantMood.thinking;
    notifyListeners();
    await _storage.saveMessages(messages);

    final result = await _gemini.respond(
      apiKey: geminiApiKey,
      model: settings.geminiModel,
      character: activeCharacter,
      userName: settings.userName,
      history: messages.sublist(0, messages.length - 1),
      userMessage: text,
      memories: memories,
      pendingTasks: tasks.where((t) => !t.isDone).toList(),
      awareness: awareness,
      imageBase64: image,
      audioBase64: audioBase64,
    );

    isThinking = false;
    _baseMood = result.mood;
    mood = result.mood;

    // Replace placeholder audio bubble with exact transcribed words
    final transcript = result.userTranscript?.trim();
    if (hasAudio && transcript != null && transcript.isNotEmpty) {
      final idx = messages.indexWhere((m) => m.id == userMsgId);
      if (idx >= 0) {
        final prev = messages[idx];
        messages[idx] = ChatMessage(
          id: prev.id,
          isUser: true,
          text: '🎙️ $transcript',
          timestamp: prev.timestamp,
          imageBase64: prev.imageBase64,
        );
        await _storage.saveMessages(messages);
      }
    }

    moodLogs.insert(
      0,
      MoodLogEntry(mood: result.mood, timestamp: DateTime.now()),
    );
    if (moodLogs.length > 60) {
      moodLogs = moodLogs.sublist(0, 60);
    }
    await _storage.saveMoodLogs(moodLogs);

    String? skillTag;
    if (result.newMemories.isNotEmpty) {
      for (final draft in result.newMemories) {
        final exists = memories.any((m) => m.text.toLowerCase() == draft.text.toLowerCase());
        if (!exists) {
          memories.insert(
            0,
            MemoryItem(
              id: _newId(),
              text: draft.text,
              category: draft.category,
              createdAt: DateTime.now(),
            ),
          );
        }
      }
      await _storage.saveMemories(memories);
      skillTag = 'Memory Saved';
    }

    if (result.newTasks.isNotEmpty) {
      for (final draft in result.newTasks) {
        tasks.insert(
          0,
          TaskItem(
            id: _newId(),
            title: draft.title,
            dueLabel: draft.dueLabel,
            createdAt: DateTime.now(),
          ),
        );
      }
      await _storage.saveTasks(tasks);
      skillTag = skillTag == null ? 'Task Added' : '$skillTag • Task';
    }

    if (result.newExpenses.isNotEmpty) {
      for (final draft in result.newExpenses) {
        expenses.insert(
          0,
          ExpenseItem(
            id: _newId(),
            title: draft.title,
            amount: draft.amount,
            category: draft.category,
            isIncome: draft.isIncome,
            createdAt: DateTime.now(),
          ),
        );
      }
      await _storage.saveExpenses(expenses);
      skillTag = skillTag == null ? '৳ Expense' : '$skillTag • ৳ Expense';
    }

    if (result.searchQuery != null && result.searchQuery!.isNotEmpty) {
      skillTag = 'Web Search';
      await openWebSearch(result.searchQuery!);
    }

    final effectiveText = (transcript != null && transcript.isNotEmpty) ? transcript : text;
    final actionToRun = result.action ??
        (effectiveText.isNotEmpty ? _actions.detectLocalCommand(effectiveText) : null);
    if (actionToRun != null) {
      final exec = await _actions.execute(
        actionToRun,
        onWebSearch: openWebSearch,
        onYouTubeSearch: openYouTubeSearch,
        onMaps: openMaps,
        onDial: openDialer,
      );
      if (exec.tag != null) {
        skillTag = skillTag == null ? exec.tag : '$skillTag • ${exec.tag}';
      } else if (exec.fallbackNoticeBn != null) {
        statusBanner = exec.fallbackNoticeBn;
      }
    }

    if (result.usedDemoMode && skillTag == null) {
      skillTag = 'Demo Mode';
    }

    _appendAssistantMessage(result.reply, result.mood, skillTag: skillTag);

    if (settings.autoSpeak) {
      await _speakWithCurrentVoice(result.reply, result.mood);
    } else if (settings.alwaysOnMic && _isAppForeground && !_micPausedByUser) {
      _scheduleAlwaysOnRestart(delayMs: 500);
    }
  }

  void _appendAssistantMessage(String text, AssistantMood replyMood, {String? skillTag}) {
    messages.add(ChatMessage(
      id: _newId(),
      isUser: false,
      text: text,
      timestamp: DateTime.now(),
      mood: replyMood,
      skillTag: skillTag,
    ));
    _storage.saveMessages(messages);
    notifyListeners();
  }

  Future<void> clearChat() async {
    messages = [
      ChatMessage(
        id: _newId(),
        isUser: false,
        text: activeCharacter.greetingBn,
        timestamp: DateTime.now(),
        mood: AssistantMood.calm,
      ),
    ];
    await _storage.saveMessages(messages);
    notifyListeners();
  }

  // Memory operations
  Future<void> addMemory(String text, MemoryCategory category) async {
    if (text.trim().isEmpty) return;
    memories.insert(
      0,
      MemoryItem(
        id: _newId(),
        text: text.trim(),
        category: category,
        createdAt: DateTime.now(),
      ),
    );
    await _storage.saveMemories(memories);
    notifyListeners();
  }

  Future<void> togglePinMemory(String id) async {
    memories = memories
        .map((m) => m.id == id ? m.copyWith(pinned: !m.pinned) : m)
        .toList();
    memories.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    await _storage.saveMemories(memories);
    notifyListeners();
  }

  Future<void> deleteMemory(String id) async {
    memories.removeWhere((m) => m.id == id);
    await _storage.saveMemories(memories);
    notifyListeners();
  }

  // Task operations
  Future<void> addTask(String title, {String? dueLabel}) async {
    if (title.trim().isEmpty) return;
    tasks.insert(
      0,
      TaskItem(
        id: _newId(),
        title: title.trim(),
        dueLabel: dueLabel?.trim().isEmpty == true ? null : dueLabel?.trim(),
        createdAt: DateTime.now(),
      ),
    );
    await _storage.saveTasks(tasks);
    notifyListeners();
  }

  Future<void> toggleTask(String id) async {
    tasks = tasks
        .map((t) => t.id == id ? t.copyWith(isDone: !t.isDone) : t)
        .toList();
    await _storage.saveTasks(tasks);
    notifyListeners();
  }

  Future<void> deleteTask(String id) async {
    tasks.removeWhere((t) => t.id == id);
    await _storage.saveTasks(tasks);
    notifyListeners();
  }

  // Expense & Income operations
  Future<void> addExpense({
    required String title,
    required double amount,
    String category = 'সাধারণ',
    bool isIncome = false,
  }) async {
    if (amount <= 0) return;
    expenses.insert(
      0,
      ExpenseItem(
        id: _newId(),
        title: title.trim().isEmpty ? (isIncome ? 'আয়' : 'খরচ') : title.trim(),
        amount: amount,
        category: category.trim().isEmpty ? 'সাধারণ' : category.trim(),
        isIncome: isIncome,
        createdAt: DateTime.now(),
      ),
    );
    await _storage.saveExpenses(expenses);
    notifyListeners();
  }

  Future<void> deleteExpense(String id) async {
    expenses.removeWhere((e) => e.id == id);
    await _storage.saveExpenses(expenses);
    notifyListeners();
  }

  String get activeVoiceName => settings.geminiVoiceOverride.trim().isNotEmpty
      ? settings.geminiVoiceOverride.trim()
      : activeCharacter.geminiVoiceName;

  Future<void> _speakWithCurrentVoice(String text, AssistantMood speakMood) async {
    final res = await _voice.speak(
      text,
      character: activeCharacter,
      locale: settings.voiceLocale,
      mood: speakMood,
      apiKey: geminiApiKey,
      useGeminiNeuralVoice: settings.useGeminiNeuralVoice,
      ttsModel: settings.ttsModel,
      voiceOverride: settings.geminiVoiceOverride,
      isLateNight: awareness.isLateNight,
    );
    if (res.noticeBn != null && res.noticeBn!.isNotEmpty) {
      statusBanner = res.noticeBn;
      notifyListeners();
    }
  }

  Future<String?> previewVoice() async {
    final sample = activeCharacter.id == 'jarvis'
        ? 'হ্যালো ${settings.userName}, আমি জারভিস। ভয়েসটা কেমন শোনাচ্ছে, এখন কি ন্যাচারাল লাগছে?'
        : (activeCharacter.id == 'bondhu'
            ? 'কি রে দোস্ত ${settings.userName}! বল তো, এই ভয়েসটা কেমন লাগছে?'
            : 'হুম... ${settings.userName}, শোনো না—এখন আমার ভয়েসটা কেমন লাগছে? আগের মতো রোবোটিক না তো?');
    final res = await _voice.speak(
      sample,
      character: activeCharacter,
      locale: settings.voiceLocale,
      mood: AssistantMood.caring,
      apiKey: geminiApiKey,
      useGeminiNeuralVoice: settings.useGeminiNeuralVoice,
      ttsModel: settings.ttsModel,
      voiceOverride: settings.geminiVoiceOverride,
      isLateNight: false,
    );
    if (res.usedNeural) {
      return 'Gemini AI ভয়েস ($activeVoiceName) চলছে!';
    }
    return res.noticeBn ?? 'সিস্টেম ভয়েস চলছে।';
  }

  // Character operations
  Future<void> selectCharacter(String characterId) async {
    settings = settings.copyWith(selectedCharacterId: characterId);
    await _storage.saveSettings(settings);
    _baseMood = AssistantMood.happy;
    mood = AssistantMood.happy;
    final greeting = activeCharacter.greetingBn;
    _appendAssistantMessage(greeting, AssistantMood.happy, skillTag: activeCharacter.name);
    if (settings.autoSpeak) {
      await _speakWithCurrentVoice(greeting, AssistantMood.happy);
    }
  }

  Future<void> addCustomCharacter(CharacterPersona persona) async {
    customCharacters.add(persona);
    await _storage.saveCustomCharacters(customCharacters);
    await selectCharacter(persona.id);
  }

  Future<void> deleteCustomCharacter(String id) async {
    customCharacters.removeWhere((c) => c.id == id);
    if (settings.selectedCharacterId == id) {
      settings = settings.copyWith(selectedCharacterId: CharacterPersona.defaults.first.id);
      await _storage.saveSettings(settings);
    }
    await _storage.saveCustomCharacters(customCharacters);
    notifyListeners();
  }

  // Settings & API Key
  Future<void> updateSettings(AppSettings updated) async {
    settings = updated;
    await _storage.saveSettings(settings);
    notifyListeners();
  }

  Future<void> saveGeminiApiKey(String key) async {
    geminiApiKey = key.trim();
    await _storage.saveGeminiApiKey(geminiApiKey);
    notifyListeners();
  }

  Future<(bool, String)> testGeminiConnection() {
    return _gemini.testConnection(
      apiKey: geminiApiKey,
      model: settings.geminiModel,
    );
  }

  // Supabase optional cloud sync
  Future<CloudSyncResult> pushToCloud() async {
    isSyncing = true;
    notifyListeners();
    final res = await _cloud.push(
      settings: settings,
      memories: memories,
      tasks: tasks,
    );
    isSyncing = false;
    notifyListeners();
    return res;
  }

  Future<CloudSyncResult> pullFromCloud() async {
    isSyncing = true;
    notifyListeners();
    final (res, remoteMemories, remoteTasks) = await _cloud.pull(settings: settings);
    if (remoteMemories != null) {
      memories = remoteMemories;
      await _storage.saveMemories(memories);
    }
    if (remoteTasks != null) {
      tasks = remoteTasks;
      await _storage.saveTasks(tasks);
    }
    isSyncing = false;
    notifyListeners();
    return res;
  }

  // External Quick Skills
  Future<void> openWebSearch(String query) async {
    final uri = Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(query)}');
    await _launch(uri);
  }

  Future<void> openYouTubeSearch(String query) async {
    final uri = Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}');
    await _launch(uri);
  }

  Future<void> openMaps(String query) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}');
    await _launch(uri);
  }

  Future<void> openDialer(String number) async {
    final uri = Uri.parse('tel:${number.trim()}');
    await _launch(uri);
  }

  Future<void> openUrl(String url) async {
    await _launch(Uri.parse(url));
  }

  Future<void> _launch(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void clearStatusBanner() {
    statusBanner = null;
    notifyListeners();
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}_${messages.length}_${memories.length}';

  @override
  void dispose() {
    _disposed = true;
    _restartMicTimer?.cancel();
    _silenceSendTimer?.cancel();
    _ampTimer?.cancel();
    if (_recordingNativeAudio) {
      _recordingNativeAudio = false;
      DeviceActionService.cancelAudioRecording();
    }
    _voice.dispose();
    super.dispose();
  }
}
