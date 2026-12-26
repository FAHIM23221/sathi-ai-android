import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class StorageService {
  static const _kMessages = 'sathi_messages_v1';
  static const _kMemories = 'sathi_memories_v1';
  static const _kTasks = 'sathi_tasks_v1';
  static const _kCharacters = 'sathi_custom_chars_v1';
  static const _kSettings = 'sathi_settings_v1';
  static const _kGeminiKey = 'sathi_gemini_api_key_v1';
  static const _kGeminiKeyFallback = 'sathi_gemini_api_key_fallback_v1';
  static const _envGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _sp async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String> loadGeminiApiKey() async {
    try {
      final stored = await _secureStorage.read(key: _kGeminiKey);
      if (stored != null && stored.trim().isNotEmpty) {
        return stored.trim();
      }
    } catch (_) {
      final sp = await _sp;
      final fallback = sp.getString(_kGeminiKeyFallback);
      if (fallback != null && fallback.trim().isNotEmpty) {
        return fallback.trim();
      }
    }
    return _envGeminiKey.trim();
  }

  Future<void> saveGeminiApiKey(String key) async {
    final trimmed = key.trim();
    final sp = await _sp;
    try {
      if (trimmed.isEmpty) {
        await _secureStorage.delete(key: _kGeminiKey);
      } else {
        await _secureStorage.write(key: _kGeminiKey, value: trimmed);
      }
      await sp.remove(_kGeminiKeyFallback);
    } catch (_) {
      if (trimmed.isEmpty) {
        await sp.remove(_kGeminiKeyFallback);
      } else {
        await sp.setString(_kGeminiKeyFallback, trimmed);
      }
    }
  }

  Future<AppSettings> loadSettings() async {
    final sp = await _sp;
    final raw = sp.getString(_kSettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final sp = await _sp;
    await sp.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  Future<List<ChatMessage>> loadMessages() async {
    final sp = await _sp;
    final raw = sp.getString(_kMessages);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMessages(List<ChatMessage> messages) async {
    final sp = await _sp;
    // Keep last 80 messages without massive base64 payloads bloating SharedPreferences
    final trimmed = messages.length > 80 ? messages.sublist(messages.length - 80) : messages;
    final sanitized = trimmed
        .map((m) => ChatMessage(
              id: m.id,
              isUser: m.isUser,
              text: m.text,
              timestamp: m.timestamp,
              mood: m.mood,
              skillTag: m.skillTag,
            ))
        .toList();
    await sp.setString(
      _kMessages,
      AppSettings.encodeList(sanitized, (m) => m.toJson()),
    );
  }

  Future<List<MemoryItem>> loadMemories() async {
    final sp = await _sp;
    final raw = sp.getString(_kMemories);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(MemoryItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMemories(List<MemoryItem> memories) async {
    final sp = await _sp;
    await sp.setString(
      _kMemories,
      AppSettings.encodeList(memories, (m) => m.toJson()),
    );
  }

  Future<List<TaskItem>> loadTasks() async {
    final sp = await _sp;
    final raw = sp.getString(_kTasks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(TaskItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTasks(List<TaskItem> tasks) async {
    final sp = await _sp;
    await sp.setString(
      _kTasks,
      AppSettings.encodeList(tasks, (t) => t.toJson()),
    );
  }

  Future<List<CharacterPersona>> loadCustomCharacters() async {
    final sp = await _sp;
    final raw = sp.getString(_kCharacters);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(CharacterPersona.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCustomCharacters(List<CharacterPersona> chars) async {
    final sp = await _sp;
    await sp.setString(
      _kCharacters,
      AppSettings.encodeList(chars, (c) => c.toJson()),
    );
  }
}
