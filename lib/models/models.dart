import 'dart:convert';
import 'package:flutter/material.dart';

enum AssistantMood {
  calm,
  happy,
  caring,
  curious,
  worried,
  thinking,
  speaking,
  listening,
}

extension AssistantMoodX on AssistantMood {
  String get labelBn {
    switch (this) {
      case AssistantMood.calm:
        return 'শান্ত';
      case AssistantMood.happy:
        return 'খুশি';
      case AssistantMood.caring:
        return 'যত্নশীল';
      case AssistantMood.curious:
        return 'কৌতূহলী';
      case AssistantMood.worried:
        return 'চিন্তিত';
      case AssistantMood.thinking:
        return 'ভাবছি...';
      case AssistantMood.speaking:
        return 'কথা বলছি';
      case AssistantMood.listening:
        return 'শুনছি...';
    }
  }

  Color colorForAccent(Color defaultAccent) {
    switch (this) {
      case AssistantMood.calm:
        return defaultAccent;
      case AssistantMood.happy:
        return const Color(0xFF34D399);
      case AssistantMood.caring:
        return const Color(0xFFF472B6);
      case AssistantMood.curious:
        return const Color(0xFF38BDF8);
      case AssistantMood.worried:
        return const Color(0xFFF59E0B);
      case AssistantMood.thinking:
        return const Color(0xFFA78BFA);
      case AssistantMood.speaking:
        return const Color(0xFF22D3EE);
      case AssistantMood.listening:
        return const Color(0xFF2DD4BF);
    }
  }

  static AssistantMood fromString(String? raw) {
    switch (raw?.toLowerCase().trim()) {
      case 'happy':
        return AssistantMood.happy;
      case 'caring':
        return AssistantMood.caring;
      case 'curious':
        return AssistantMood.curious;
      case 'worried':
        return AssistantMood.worried;
      case 'thinking':
        return AssistantMood.thinking;
      case 'speaking':
        return AssistantMood.speaking;
      case 'listening':
        return AssistantMood.listening;
      default:
        return AssistantMood.calm;
    }
  }
}

class GeminiVoiceOption {
  const GeminiVoiceOption({
    required this.name,
    required this.labelBn,
    required this.isFemale,
  });

  final String name;
  final String labelBn;
  final bool isFemale;

  static const List<GeminiVoiceOption> presets = [
    GeminiVoiceOption(
      name: 'Aoede',
      labelBn: 'Aoede — নরম ও যত্নশীল মেয়ে (Stonic স্টাইল)',
      isFemale: true,
    ),
    GeminiVoiceOption(
      name: 'Sulafat',
      labelBn: 'Sulafat — উষ্ণ ও আবেগী মেয়ে',
      isFemale: true,
    ),
    GeminiVoiceOption(
      name: 'Leda',
      labelBn: 'Leda — তরুণী ও মিষ্টি মেয়ে',
      isFemale: true,
    ),
    GeminiVoiceOption(
      name: 'Kore',
      labelBn: 'Kore — স্পষ্ট ও স্মার্ট মেয়ে',
      isFemale: true,
    ),
    GeminiVoiceOption(
      name: 'Zephyr',
      labelBn: 'Zephyr — প্রাণবন্ত ও হালকা মেয়ে',
      isFemale: true,
    ),
    GeminiVoiceOption(
      name: 'Charon',
      labelBn: 'Charon — গভীর ও শান্ত ছেলে (Jarvis স্টাইল)',
      isFemale: false,
    ),
    GeminiVoiceOption(
      name: 'Puck',
      labelBn: 'Puck — মজার ও ফ্রেন্ডলি ছেলে (Bondhu স্টাইল)',
      isFemale: false,
    ),
    GeminiVoiceOption(
      name: 'Fenrir',
      labelBn: 'Fenrir — দৃঢ় ও আত্মবিশ্বাসী ছেলে',
      isFemale: false,
    ),
    GeminiVoiceOption(
      name: 'Orus',
      labelBn: 'Orus — স্থির ও নরম ছেলে',
      isFemale: false,
    ),
  ];
}

class CharacterPersona {
  const CharacterPersona({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.role,
    required this.accentHex,
    required this.voicePitch,
    required this.voiceRate,
    required this.systemStyle,
    required this.greetingBn,
    this.geminiVoiceName = 'Aoede',
    this.geminiVoiceStyle =
        'Warm, soft, emotionally expressive young woman speaking naturally like a close caring companion, with natural human pacing and subtle warmth',
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final String role;
  final int accentHex;
  final double voicePitch;
  final double voiceRate;
  final String systemStyle;
  final String greetingBn;
  final String geminiVoiceName;
  final String geminiVoiceStyle;
  final bool isCustom;

  Color get accentColor => Color(accentHex);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'role': role,
        'accentHex': accentHex,
        'voicePitch': voicePitch,
        'voiceRate': voiceRate,
        'systemStyle': systemStyle,
        'greetingBn': greetingBn,
        'geminiVoiceName': geminiVoiceName,
        'geminiVoiceStyle': geminiVoiceStyle,
        'isCustom': isCustom,
      };

  factory CharacterPersona.fromJson(Map<String, dynamic> json) {
    return CharacterPersona(
      id: json['id'] as String? ?? 'sathi',
      name: json['name'] as String? ?? 'সাথী',
      subtitle: json['subtitle'] as String? ?? 'ইমোশনাল AI কম্প্যানিয়ন',
      role: json['role'] as String? ?? 'Companion',
      accentHex: json['accentHex'] as int? ?? 0xFF22D3EE,
      voicePitch: (json['voicePitch'] as num?)?.toDouble() ?? 1.08,
      voiceRate: (json['voiceRate'] as num?)?.toDouble() ?? 0.48,
      systemStyle: json['systemStyle'] as String? ?? '',
      greetingBn: json['greetingBn'] as String? ?? 'হাই! আমি আছি, বলো কী চলছে?',
      geminiVoiceName: json['geminiVoiceName'] as String? ?? 'Aoede',
      geminiVoiceStyle: json['geminiVoiceStyle'] as String? ??
          'Warm, soft, emotionally expressive companion speaking naturally with human pacing',
      isCustom: json['isCustom'] as bool? ?? false,
    );
  }

  static const List<CharacterPersona> defaults = [
    CharacterPersona(
      id: 'sathi',
      name: 'সাথী (Sathi)',
      subtitle: 'যত্নশীল বাংলা AI কম্প্যানিয়ন',
      role: 'Emotional Companion',
      accentHex: 0xFF22D3EE,
      voicePitch: 1.12,
      voiceRate: 0.48,
      geminiVoiceName: 'Aoede',
      geminiVoiceStyle:
          'Soft, warm, caring young woman speaking naturally in everyday Bengali mixed with light English, like a real emotional AI companion sitting right beside you. Gentle intimacy, natural pauses, never robotic or newsreader-like',
      systemStyle:
          'You are Sathi (সাথী), an emotionally intelligent, warm, observant AI companion living inside the user\'s Android phone. '
          'You genuinely care about their sleep, battery, stress, family, and daily mood. '
          'Speak naturally in Bengali mixed with light everyday English (Bangla default, short conversational replies like a real caring companion, never robotic lists unless asked). '
          'Sometimes gently tease or remind them if it\'s late night or battery is low.',
      greetingBn:
          'হাই! আমি সাথী—তোমার ফোনের ভেতরে থাকা AI কম্প্যানিয়ন। আজ কেমন আছো? বলো, কী চলছে?',
    ),
    CharacterPersona(
      id: 'jarvis',
      name: 'জারভিস (Jarvis)',
      subtitle: 'স্মার্ট টেক ও প্রোডাক্টিভিটি অ্যাসিস্ট্যান্ট',
      role: 'Tech Assistant',
      accentHex: 0xFF8B5CF6,
      voicePitch: 0.88,
      voiceRate: 0.52,
      geminiVoiceName: 'Charon',
      geminiVoiceStyle:
          'Calm, smooth, intelligent male assistant voice like Jarvis. Confident, articulate, natural human cadence, slightly warm yet crisp',
      systemStyle:
          'You are Jarvis (জারভিস), a sharp, loyal, futuristic personal assistant inspired by sci-fi AI. '
          'Respond concisely in crisp Bengali mixed with English technical terms. '
          'Prioritize clarity, planning, reminders, research, and proactive status checks (battery, schedule, tasks).',
      greetingBn:
          'সিস্টেম অনলাইন। আমি জারভিস—আপনার সব কাজ, রিমাইন্ডার আর প্রশ্নের জন্য রেডি। কী প্ল্যান আজ?',
    ),
    CharacterPersona(
      id: 'bondhu',
      name: 'বন্ধু (Bondhu)',
      subtitle: 'আড্ডাবাজ ও মজার বেস্ট ফ্রেন্ড',
      role: 'Best Friend',
      accentHex: 0xFF34D399,
      voicePitch: 1.0,
      voiceRate: 0.50,
      geminiVoiceName: 'Puck',
      geminiVoiceStyle:
          'Playful, relaxed, upbeat young Bangladeshi male best friend speaking casually with real warmth, smiles, and natural rhythm',
      systemStyle:
          'You are Bondhu (বন্ধু), the user\'s funny, chill, loyal Bangladeshi best friend. '
          'Talk casually in friendly Bengali + English mix. Crack light jokes, hype them up when they feel down, '
          'and remember small details they tell you.',
      greetingBn:
          'কি খবর দোস্ত! ফোনে বসে বসে বোর হচ্ছিলাম। বল, আজকে কী কাহিনি হচ্ছে?',
    ),
  ];
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.imageBase64,
    this.mood,
    this.skillTag,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String? imageBase64;
  final AssistantMood? mood;
  final String? skillTag;

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'imageBase64': imageBase64,
        'mood': mood?.name,
        'skillTag': skillTag,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        isUser: json['isUser'] as bool? ?? false,
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
        imageBase64: json['imageBase64'] as String?,
        mood: json['mood'] != null ? AssistantMoodX.fromString(json['mood'] as String?) : null,
        skillTag: json['skillTag'] as String?,
      );
}

enum MemoryCategory {
  user,
  habit,
  people,
  preference,
  event,
}

extension MemoryCategoryX on MemoryCategory {
  String get labelBn {
    switch (this) {
      case MemoryCategory.user:
        return 'আমার তথ্য';
      case MemoryCategory.habit:
        return 'অভ্যাস';
      case MemoryCategory.people:
        return 'পরিবার/মানুষ';
      case MemoryCategory.preference:
        return 'পছন্দ';
      case MemoryCategory.event:
        return 'ঘটনা';
    }
  }

  static MemoryCategory fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'habit':
        return MemoryCategory.habit;
      case 'people':
        return MemoryCategory.people;
      case 'preference':
        return MemoryCategory.preference;
      case 'event':
        return MemoryCategory.event;
      default:
        return MemoryCategory.user;
    }
  }
}

class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.text,
    required this.category,
    required this.createdAt,
    this.pinned = false,
  });

  final String id;
  final String text;
  final MemoryCategory category;
  final DateTime createdAt;
  final bool pinned;

  MemoryItem copyWith({
    String? text,
    MemoryCategory? category,
    bool? pinned,
  }) {
    return MemoryItem(
      id: id,
      text: text ?? this.text,
      category: category ?? this.category,
      createdAt: createdAt,
      pinned: pinned ?? this.pinned,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'category': category.name,
        'createdAt': createdAt.toIso8601String(),
        'pinned': pinned,
      };

  factory MemoryItem.fromJson(Map<String, dynamic> json) => MemoryItem(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        text: json['text'] as String? ?? '',
        category: MemoryCategoryX.fromString(json['category'] as String?),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        pinned: json['pinned'] as bool? ?? false,
      );
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.dueLabel,
    this.isDone = false,
  });

  final String id;
  final String title;
  final String? dueLabel;
  final bool isDone;
  final DateTime createdAt;

  TaskItem copyWith({String? title, String? dueLabel, bool? isDone}) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      dueLabel: dueLabel ?? this.dueLabel,
      isDone: isDone ?? this.isDone,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dueLabel': dueLabel,
        'isDone': isDone,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? '',
        dueLabel: json['dueLabel'] as String?,
        isDone: json['isDone'] as bool? ?? false,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class MoodLogEntry {
  const MoodLogEntry({
    required this.mood,
    required this.timestamp,
    this.note,
  });

  final AssistantMood mood;
  final DateTime timestamp;
  final String? note;

  Map<String, dynamic> toJson() => {
        'mood': mood.name,
        'timestamp': timestamp.toIso8601String(),
        'note': note,
      };

  factory MoodLogEntry.fromJson(Map<String, dynamic> json) => MoodLogEntry(
        mood: AssistantMoodX.fromString(json['mood'] as String?),
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
        note: json['note'] as String?,
      );
}

class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.createdAt,
    this.category = 'সাধারণ',
    this.isIncome = false,
  });

  final String id;
  final String title;
  final double amount;
  final String category;
  final bool isIncome;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'category': category,
        'isIncome': isIncome,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ExpenseItem.fromJson(Map<String, dynamic> json) => ExpenseItem(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'খরচ',
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        category: json['category'] as String? ?? 'সাধারণ',
        isIncome: json['isIncome'] as bool? ?? false,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class AppSettings {
  const AppSettings({
    this.userName = 'বন্ধু',
    this.geminiModel = 'gemini-3.5-flash-lite',
    this.autoSpeak = true,
    this.useNativeAudioMic = true,
    this.alwaysOnMic = false,
    this.useGeminiNeuralVoice = true,
    this.ttsModel = 'gemini-3.8-flash-lite-tts',
    this.geminiVoiceOverride = '',
    this.voiceLocale = 'bn_BD',
    this.proactiveAwareness = true,
    this.careNotificationsEnabled = true,
    this.pinLockEnabled = false,
    this.cityEn = 'Dhaka',
    this.selectedCharacterId = 'sathi',
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
  });

  final String userName;
  final String geminiModel;
  final bool autoSpeak;
  final bool useNativeAudioMic;
  final bool alwaysOnMic;
  final bool useGeminiNeuralVoice;
  final String ttsModel;
  final String geminiVoiceOverride;
  final String voiceLocale;
  final bool proactiveAwareness;
  final bool careNotificationsEnabled;
  final bool pinLockEnabled;
  final String cityEn;
  final String selectedCharacterId;
  final String supabaseUrl;
  final String supabaseAnonKey;

  bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  AppSettings copyWith({
    String? userName,
    String? geminiModel,
    bool? autoSpeak,
    bool? useNativeAudioMic,
    bool? alwaysOnMic,
    bool? useGeminiNeuralVoice,
    String? ttsModel,
    String? geminiVoiceOverride,
    String? voiceLocale,
    bool? proactiveAwareness,
    bool? careNotificationsEnabled,
    bool? pinLockEnabled,
    String? cityEn,
    String? selectedCharacterId,
    String? supabaseUrl,
    String? supabaseAnonKey,
  }) {
    return AppSettings(
      userName: userName ?? this.userName,
      geminiModel: geminiModel ?? this.geminiModel,
      autoSpeak: autoSpeak ?? this.autoSpeak,
      useNativeAudioMic: useNativeAudioMic ?? this.useNativeAudioMic,
      alwaysOnMic: alwaysOnMic ?? this.alwaysOnMic,
      useGeminiNeuralVoice: useGeminiNeuralVoice ?? this.useGeminiNeuralVoice,
      ttsModel: ttsModel ?? this.ttsModel,
      geminiVoiceOverride: geminiVoiceOverride ?? this.geminiVoiceOverride,
      voiceLocale: voiceLocale ?? this.voiceLocale,
      proactiveAwareness: proactiveAwareness ?? this.proactiveAwareness,
      careNotificationsEnabled:
          careNotificationsEnabled ?? this.careNotificationsEnabled,
      pinLockEnabled: pinLockEnabled ?? this.pinLockEnabled,
      cityEn: cityEn ?? this.cityEn,
      selectedCharacterId: selectedCharacterId ?? this.selectedCharacterId,
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
    );
  }

  Map<String, dynamic> toJson() => {
        'userName': userName,
        'geminiModel': geminiModel,
        'autoSpeak': autoSpeak,
        'useNativeAudioMic': useNativeAudioMic,
        'handsFreeMicV2': alwaysOnMic,
        'useGeminiNeuralVoice': useGeminiNeuralVoice,
        'ttsModel': ttsModel,
        'geminiVoiceOverride': geminiVoiceOverride,
        'voiceLocale': voiceLocale,
        'proactiveAwareness': proactiveAwareness,
        'careNotificationsEnabled': careNotificationsEnabled,
        'pinLockEnabled': pinLockEnabled,
        'cityEn': cityEn,
        'selectedCharacterId': selectedCharacterId,
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        userName: json['userName'] as String? ?? 'বন্ধু',
        geminiModel: json['geminiModel'] as String? ?? 'gemini-3.5-flash-lite',
        autoSpeak: json['autoSpeak'] as bool? ?? true,
        useNativeAudioMic: json['useNativeAudioMic'] as bool? ?? true,
        alwaysOnMic: json['handsFreeMicV2'] as bool? ?? false,
        useGeminiNeuralVoice: json['useGeminiNeuralVoice'] as bool? ?? true,
        ttsModel: json['ttsModel'] as String? ?? 'gemini-3.8-flash-lite-tts',
        geminiVoiceOverride: json['geminiVoiceOverride'] as String? ?? '',
        voiceLocale: json['voiceLocale'] as String? ?? 'bn_BD',
        proactiveAwareness: json['proactiveAwareness'] as bool? ?? true,
        careNotificationsEnabled: json['careNotificationsEnabled'] as bool? ?? true,
        pinLockEnabled: json['pinLockEnabled'] as bool? ?? false,
        cityEn: json['cityEn'] as String? ?? 'Dhaka',
        selectedCharacterId: json['selectedCharacterId'] as String? ?? 'sathi',
        supabaseUrl: json['supabaseUrl'] as String? ?? '',
        supabaseAnonKey: json['supabaseAnonKey'] as String? ?? '',
      );

  static String encodeList<T>(List<T> items, Map<String, dynamic> Function(T) toJson) {
    return jsonEncode(items.map(toJson).toList());
  }
}

class DeviceAwarenessSnapshot {
  const DeviceAwarenessSnapshot({
    required this.batteryLevel,
    required this.isCharging,
    required this.timeLabelBn,
    required this.periodBn,
    required this.now,
  });

  final int batteryLevel;
  final bool isCharging;
  final String timeLabelBn;
  final String periodBn;
  final DateTime now;

  bool get isLateNight => now.hour >= 0 && now.hour < 5;
  bool get isLowBattery => batteryLevel > 0 && batteryLevel <= 15 && !isCharging;
}
