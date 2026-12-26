import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import 'awareness_service.dart';
import 'cloud_sync_service.dart';
import 'device_action_service.dart';
import 'gemini_service.dart';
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
      if (settings.alwaysOnMic &&
          _isAppForeground &&
          !_micPausedByUser &&
          !isSpeaking &&
          !isThinking &&
          !_voice.isSpeechLocked) {
        _scheduleAlwaysOnRestart(delayMs: 1100);
      }
    };
  }

  Timer? _restartMicTimer;
  bool _isAppForeground = true;
  bool _micPausedByUser = false;
  bool _disposed = false;
  int _consecutiveMicFailures = 0;

  bool get isAlwaysOnLiveActive =>
      settings.alwaysOnMic && _isAppForeground && !_micPausedByUser;

  final StorageService _storage = StorageService();
  final AwarenessService _awareness = AwarenessService();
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
  double soundLevel = 0.0;
  String liveTranscript = '';
  String? statusBanner;

  String geminiApiKey = '';
  AppSettings settings = const AppSettings();
  List<CharacterPersona> customCharacters = [];
  List<ChatMessage> messages = [];
  List<MemoryItem> memories = [];
  List<TaskItem> tasks = [];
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

  Future<void> init() async {
    settings = await _storage.loadSettings();
    geminiApiKey = await _storage.loadGeminiApiKey();
    customCharacters = await _storage.loadCustomCharacters();
    memories = await _storage.loadMemories();
    tasks = await _storage.loadTasks();
    messages = await _storage.loadMessages();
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

    initialized = true;
    notifyListeners();

    if (settings.alwaysOnMic && _isAppForeground && !_micPausedByUser) {
      _scheduleAlwaysOnRestart(delayMs: 650);
    }
  }

  Future<void> setAppForeground(bool isForeground) async {
    _isAppForeground = isForeground;
    if (!isForeground) {
      _restartMicTimer?.cancel();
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

  Future<void> _startSilentListening({bool fromAutoLoop = false}) async {
    if (fromAutoLoop && (isSpeaking || isThinking || _voice.isSpeechLocked)) {
      return;
    }
    if (!fromAutoLoop) {
      await _voice.stopSpeaking();
    }
    liveTranscript = '';
    final ok = await _voice.startListening(
      locale: settings.voiceLocale,
      muteBeep: true,
      onResult: (words, isFinal) async {
        _consecutiveMicFailures = 0;
        liveTranscript = words;
        notifyListeners();
        if (isFinal && words.trim().isNotEmpty) {
          final finalText = words.trim();
          liveTranscript = '';
          _restartMicTimer?.cancel();
          await _voice.stopListening(unmuteBeep: false);
          await sendMessage(finalText);
        }
      },
    );
    if (!ok) {
      _consecutiveMicFailures++;
      if (!fromAutoLoop || _consecutiveMicFailures == 1) {
        statusBanner = 'মাইক্রোফোন পারমিশন বা স্পিচ রিকগনিশন পাওয়া যায়নি।';
        notifyListeners();
      }
      if (settings.alwaysOnMic && _consecutiveMicFailures < 5 && _isAppForeground && !_micPausedByUser) {
        _scheduleAlwaysOnRestart(delayMs: 1600);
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
    if (isListening || (settings.alwaysOnMic && !_micPausedByUser)) {
      _micPausedByUser = true;
      _restartMicTimer?.cancel();
      final pending = liveTranscript.trim();
      liveTranscript = '';
      await _voice.stopListening(unmuteBeep: !settings.alwaysOnMic);
      if (pending.isNotEmpty) {
        await sendMessage(pending);
      }
      notifyListeners();
      return;
    }

    _micPausedByUser = false;
    _consecutiveMicFailures = 0;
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

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    final image = pendingImageBase64;
    if (text.isEmpty && (image == null || image.isEmpty)) return;

    _restartMicTimer?.cancel();
    await _voice.stopListening(unmuteBeep: false);
    await _voice.stopSpeaking();
    await refreshAwareness();

    final displayText = text.isEmpty ? '📷 ছবি পাঠিয়েছি—এতে কী আছে?' : text;
    messages.add(ChatMessage(
      id: _newId(),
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
    );

    isThinking = false;
    _baseMood = result.mood;
    mood = result.mood;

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

    if (result.searchQuery != null && result.searchQuery!.isNotEmpty) {
      skillTag = 'Web Search';
      await openWebSearch(result.searchQuery!);
    }

    final actionToRun = result.action ?? _actions.detectLocalCommand(text);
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
    _voice.dispose();
    super.dispose();
  }
}
