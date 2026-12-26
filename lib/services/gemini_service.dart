import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';
import 'device_action_service.dart';

class GeminiMemoryDraft {
  const GeminiMemoryDraft({required this.text, required this.category});
  final String text;
  final MemoryCategory category;
}

class GeminiTaskDraft {
  const GeminiTaskDraft({required this.title, this.dueLabel});
  final String title;
  final String? dueLabel;
}

class GeminiTurnResult {
  const GeminiTurnResult({
    required this.reply,
    required this.mood,
    this.newMemories = const [],
    this.newTasks = const [],
    this.searchQuery,
    this.action,
    this.usedDemoMode = false,
  });

  final String reply;
  final AssistantMood mood;
  final List<GeminiMemoryDraft> newMemories;
  final List<GeminiTaskDraft> newTasks;
  final String? searchQuery;
  final DeviceActionDraft? action;
  final bool usedDemoMode;
}

class GeminiService {
  Future<GeminiTurnResult> respond({
    required String apiKey,
    required String model,
    required CharacterPersona character,
    required String userName,
    required List<ChatMessage> history,
    required String userMessage,
    required List<MemoryItem> memories,
    required List<TaskItem> pendingTasks,
    required DeviceAwarenessSnapshot awareness,
    String? imageBase64,
    String imageMimeType = 'image/jpeg',
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      return _demoResponse(
        character: character,
        userName: userName,
        userMessage: userMessage,
        memories: memories,
        pendingTasks: pendingTasks,
        awareness: awareness,
        hasImage: imageBase64 != null && imageBase64.isNotEmpty,
      );
    }

    final cleanModel = model.trim().isEmpty ? 'gemini-3.5-flash-lite' : model.trim();

    final systemPrompt = _buildSystemPrompt(
      character: character,
      userName: userName,
      memories: memories,
      pendingTasks: pendingTasks,
      awareness: awareness,
    );

    // Build clean alternating conversation history ending with user turn
    final contents = <Map<String, dynamic>>[];
    final recent = history.length > 14 ? history.sublist(history.length - 14) : history;
    for (final msg in recent) {
      if (msg.text.trim().isEmpty) continue;
      final role = msg.isUser ? 'user' : 'model';
      if (contents.isNotEmpty && contents.last['role'] == role) {
        final parts = contents.last['parts'] as List<dynamic>;
        parts.add({'text': msg.text});
      } else {
        contents.add({
          'role': role,
          'parts': [
            {'text': msg.text},
          ],
        });
      }
    }

    final userParts = <Map<String, dynamic>>[];
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      userParts.add({
        'inlineData': {
          'mimeType': imageMimeType,
          'data': imageBase64,
        },
      });
    }
    userParts.add({
      'text': userMessage.trim().isEmpty
          ? 'এই ছবিটা দেখে আমাকে বাংলায় বলো এতে কী দেখছো।'
          : userMessage.trim(),
    });

    if (contents.isNotEmpty && contents.last['role'] == 'user') {
      final parts = contents.last['parts'] as List<dynamic>;
      parts.addAll(userParts);
    } else {
      contents.add({
        'role': 'user',
        'parts': userParts,
      });
    }

    // Safety guard: API requests must start with user and end with user
    while (contents.isNotEmpty && contents.first['role'] != 'user') {
      contents.removeAt(0);
    }

    final modelsToTry = <String>{
      cleanModel,
      'gemini-3.5-flash-lite',
      'gemini-3.8-flash',
      'gemini-2.5-flash-lite',
    }.toList();

    final body = {
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.85,
        'maxOutputTokens': 1024,
        'responseMimeType': 'application/json',
      },
    };

    String lastError = 'API ব্যস্ত আছে';
    for (int i = 0; i < modelsToTry.length; i++) {
      final candidateModel = modelsToTry[i];
      final targetUri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$candidateModel:generateContent?key=$cleanKey',
      );
      try {
        final resp = await http
            .post(
              targetUri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 25));

        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final candidates = data['candidates'] as List<dynamic>? ?? [];
          if (candidates.isEmpty) {
            return const GeminiTurnResult(
              reply: 'উত্তর তৈরি করতে পারিনি—আবার একটু অন্যভাবে বলবে?',
              mood: AssistantMood.curious,
            );
          }
          final parts = (candidates.first['content']?['parts'] as List<dynamic>?) ?? [];
          final rawText = parts
              .whereType<Map<String, dynamic>>()
              .map((p) => p['text'] as String? ?? '')
              .join()
              .trim();

          return _parseStructuredReply(rawText);
        }

        String errMsg = 'HTTP ${resp.statusCode}';
        try {
          final parsedErr = jsonDecode(resp.body) as Map<String, dynamic>;
          errMsg = (parsedErr['error']?['message'] as String?) ?? errMsg;
        } catch (_) {}
        lastError = errMsg;

        final isTransient = resp.statusCode == 429 ||
            resp.statusCode == 503 ||
            resp.statusCode == 500 ||
            resp.statusCode == 504 ||
            errMsg.toLowerCase().contains('high demand') ||
            errMsg.toLowerCase().contains('overloaded') ||
            errMsg.toLowerCase().contains('not found');

        if (!isTransient) {
          return GeminiTurnResult(
            reply: 'Gemini API-তে সমস্যা হয়েছে ($errMsg)। Settings-এ গিয়ে API Key বা মডেল নাম চেক করো।',
            mood: AssistantMood.worried,
          );
        }
        // Small pause before trying the fallback model
        if (i < modelsToTry.length - 1) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
      } catch (_) {
        lastError = 'নেটওয়ার্ক ত্রুটি';
      }
    }

    return GeminiTurnResult(
      reply: 'এই মুহূর্তে Gemini সার্ভার একটু ব্যস্ত ($lastError)। কয়েক সেকেন্ড পর আবার বলো তো!',
      mood: AssistantMood.worried,
    );
  }

  Future<(bool, String)> testConnection({
    required String apiKey,
    required String model,
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      return (false, 'আগে Gemini API Key লিখুন।');
    }
    final cleanModel = model.trim().isEmpty ? 'gemini-3.5-flash-lite' : model.trim();
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$cleanModel:generateContent?key=$cleanKey',
    );
    try {
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': 'Reply with OK in Bengali.'},
                  ],
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        return (true, 'কানেকশন সফল! "$cleanModel" কাজ করছে।');
      }
      String detail = 'HTTP ${resp.statusCode}';
      try {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        detail = (json['error']?['message'] as String?) ?? detail;
      } catch (_) {}
      return (false, 'ব্যর্থ: $detail');
    } catch (e) {
      return (false, 'নেটওয়ার্ক ত্রুটি: $e');
    }
  }

  String _buildSystemPrompt({
    required CharacterPersona character,
    required String userName,
    required List<MemoryItem> memories,
    required List<TaskItem> pendingTasks,
    required DeviceAwarenessSnapshot awareness,
  }) {
    final memoryLines = memories.isEmpty
        ? 'No saved memories yet.'
        : memories
            .take(30)
            .map((m) => '- [${m.category.name}] ${m.text}')
            .join('\n');

    final taskLines = pendingTasks.isEmpty
        ? 'No pending tasks.'
        : pendingTasks.take(15).map((t) => '- ${t.title}${t.dueLabel != null ? " (${t.dueLabel})" : ""}').join('\n');

    final batteryInfo = awareness.batteryLevel >= 0
        ? '${awareness.batteryLevel}% (${awareness.isCharging ? "charging" : "not charging"})'
        : 'unknown';

    return '''
${character.systemStyle}

USER PROFILE:
- Name: $userName
- Current local time: ${awareness.timeLabelBn} (${awareness.periodBn})
- Phone battery: $batteryInfo
- Late night flag: ${awareness.isLateNight}
- Low battery flag: ${awareness.isLowBattery}

SAVED MEMORIES ABOUT USER:
$memoryLines

PENDING TO-DO TASKS:
$taskLines

LANGUAGE & BEHAVIOR RULES:
- Default language is natural conversational Bengali (বাংলা লিপিতে), lightly mixed with everyday English words where natural (e.g. "battery", "task", "charger", "remind", "plan").
- Write replies like real spoken human dialogue (e.g. "হুম...", "শোনো না...", natural punctuation and warm pauses, short 1–3 sentences) so Gemini Neural TTS sounds emotional and lifelike—never formal, robotic, or bullet-heavy.
- Do NOT repeatedly mention the phone's battery level in unrelated replies! Only mention battery when the user asks about battery/charge OR when Low battery flag is true (<= 15% and not charging).
- YOU HAVE REAL ANDROID PHONE CONTROL! When the user asks to open camera, gallery, settings, wifi, flashlight/torch, set alarm, set timer, open an installed app (YouTube, WhatsApp, Facebook, Chrome, Instagram, Maps, bKash, Nagad, Calculator, etc.), call a number, search YouTube/Maps/Google—ACTUALLY return the matching "action" object AND confirm warmly in your reply (NEVER say "I cannot open camera directly"!).

OUTPUT FORMAT (STRICT JSON ONLY):
Return a single JSON object with these keys:
{
  "reply": "Your spoken response to the user in Bangla + light English mix",
  "mood": "one of: calm | happy | caring | curious | worried",
  "new_memories": [{"text": "short durable fact in Bangla/English", "category": "user|habit|people|preference|event"}],
  "new_tasks": [{"title": "actionable task", "dueLabel": "optional time/day label or null"}],
  "search_query": "optional short web search query ONLY if user explicitly asks to search Google/web, else null",
  "action": {
    "type": "open_camera | open_gallery | open_app | set_alarm | set_timer | torch_on | torch_off | open_settings | open_wifi | dial | maps | youtube | web_search",
    "target": "app name / phone number / query / alarm label or null",
    "hour": 7,
    "minute": 30,
    "seconds": 300
  }
}
Set "action" to null if no phone action was requested.
Do not include new_memories unless the user actually shared a new personal fact, habit, person, preference, or event.
Do not include new_tasks unless the user asked to add/remind a task or plan something actionable.
''';
  }

  GeminiTurnResult _parseStructuredReply(String rawText) {
    final cleaned = rawText
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```$', multiLine: true), '')
        .trim();

    try {
      final json = jsonDecode(cleaned) as Map<String, dynamic>;
      final reply = (json['reply'] as String?)?.trim() ?? '';
      final mood = AssistantMoodX.fromString(json['mood'] as String?);
      final newMemories = <GeminiMemoryDraft>[];
      final rawMemories = json['new_memories'];
      if (rawMemories is List) {
        for (final item in rawMemories) {
          if (item is Map<String, dynamic>) {
            final text = (item['text'] as String?)?.trim() ?? '';
            if (text.isNotEmpty) {
              newMemories.add(GeminiMemoryDraft(
                text: text,
                category: MemoryCategoryX.fromString(item['category'] as String?),
              ));
            }
          }
        }
      }
      final newTasks = <GeminiTaskDraft>[];
      final rawTasks = json['new_tasks'];
      if (rawTasks is List) {
        for (final item in rawTasks) {
          if (item is Map<String, dynamic>) {
            final title = (item['title'] as String?)?.trim() ?? '';
            if (title.isNotEmpty) {
              newTasks.add(GeminiTaskDraft(
                title: title,
                dueLabel: (item['dueLabel'] as String?)?.trim(),
              ));
            }
          }
        }
      }
      final searchQuery = (json['search_query'] as String?)?.trim();
      final action = DeviceActionDraft.fromJson(json['action']);
      return GeminiTurnResult(
        reply: reply.isEmpty ? rawText : reply,
        mood: mood,
        newMemories: newMemories,
        newTasks: newTasks,
        searchQuery: (searchQuery != null && searchQuery.isNotEmpty) ? searchQuery : null,
        action: action,
      );
    } catch (_) {
      return GeminiTurnResult(
        reply: cleaned.isEmpty ? 'আমি শুনছি—আবার বলো তো!' : cleaned,
        mood: AssistantMood.calm,
      );
    }
  }

  GeminiTurnResult _demoResponse({
    required CharacterPersona character,
    required String userName,
    required String userMessage,
    required List<MemoryItem> memories,
    required List<TaskItem> pendingTasks,
    required DeviceAwarenessSnapshot awareness,
    required bool hasImage,
  }) {
    final lower = userMessage.toLowerCase();
    final newMemories = <GeminiMemoryDraft>[];
    final newTasks = <GeminiTaskDraft>[];
    String? searchQuery;

    if (hasImage) {
      return GeminiTurnResult(
        reply:
            'ছবিটা পেয়েছি! Settings-এ তোমার Gemini API Key বসালে আমি ছবিটা সত্যিই দেখে বিস্তারিত বলতে পারব।',
        mood: AssistantMood.curious,
        usedDemoMode: true,
      );
    }

    final localAction = DeviceActionService().detectLocalCommand(userMessage);
    if (localAction != null) {
      final reply = switch (localAction.type) {
        'open_camera' => 'ঠিক আছে $userName, ক্যামেরা খুলে দিচ্ছি!',
        'open_gallery' => 'গ্যালারি খুলে দিচ্ছি!',
        'open_settings' => 'ফোনের Settings খুলে দিচ্ছি!',
        'open_wifi' => 'ইন্টারনেট প্যানেল খুলে দিচ্ছি!',
        'torch_on' => 'টর্চ জ্বালিয়ে দিলাম!',
        'torch_off' => 'টর্চ বন্ধ করে দিলাম!',
        'open_app' => '${localAction.target ?? "অ্যাপ"} খুলে দিচ্ছি!',
        'dial' => '${localAction.target ?? "নম্বর"} ডায়াল করছি!',
        _ => 'ঠিক আছে, কাজটা করে দিচ্ছি!',
      };
      return GeminiTurnResult(
        reply: reply,
        mood: AssistantMood.happy,
        action: localAction,
        usedDemoMode: true,
      );
    }

    // Simple local memory extraction for demo mode
    if (lower.contains('আমার নাম') || lower.contains('my name is')) {
      final clean = userMessage.trim();
      newMemories.add(GeminiMemoryDraft(text: clean, category: MemoryCategory.user));
      return GeminiTurnResult(
        reply: 'মনে রাখলাম! তোমার কথা আমার Memory ট্যাবে সেভ করে রেখেছি।',
        mood: AssistantMood.happy,
        newMemories: newMemories,
        usedDemoMode: true,
      );
    }

    if (lower.contains('ভালোবাসি') ||
        lower.contains('পছন্দ') ||
        lower.contains('i like') ||
        lower.contains('i love')) {
      newMemories.add(GeminiMemoryDraft(
        text: userMessage.trim(),
        category: MemoryCategory.preference,
      ));
      return GeminiTurnResult(
        reply: 'দারুণ! এটা আমার মনে থাকবে—Memory-তে যোগ করে নিলাম।',
        mood: AssistantMood.caring,
        newMemories: newMemories,
        usedDemoMode: true,
      );
    }

    if (lower.contains('রিমাইন্ড') ||
        lower.contains('কাজ যোগ') ||
        lower.contains('todo') ||
        lower.contains('task') ||
        lower.contains('মনে করিয়ে')) {
      final cleaned = userMessage
          .replaceAll(RegExp(r'(রিমাইন্ডার|রিমাইন্ড|কাজ যোগ করো|মনে করিয়ে দিও|add task|todo)', caseSensitive: false), '')
          .trim();
      final title = cleaned.isEmpty ? userMessage.trim() : cleaned;
      newTasks.add(GeminiTaskDraft(title: title, dueLabel: 'আজকে'));
      return GeminiTurnResult(
        reply: 'ঠিক আছে $userName! "$title" তোমার Skills ট্যাবের To-Do লিস্টে যোগ করে দিয়েছি।',
        mood: AssistantMood.happy,
        newTasks: newTasks,
        usedDemoMode: true,
      );
    }

    if (lower.contains('search') || lower.contains('সার্চ') || lower.contains('গুগল')) {
      searchQuery = userMessage
          .replaceAll(RegExp(r'(search|সার্চ করো|সার্চ|গুগল)', caseSensitive: false), '')
          .trim();
      if (searchQuery.isEmpty) searchQuery = userMessage;
      return GeminiTurnResult(
        reply: '"$searchQuery" নিয়ে ওয়েব সার্চ খুলে দিচ্ছি!',
        mood: AssistantMood.curious,
        searchQuery: searchQuery,
        usedDemoMode: true,
      );
    }

    if (lower.contains('ব্যাটারি') || lower.contains('battery') || lower.contains('চার্জ')) {
      if (awareness.batteryLevel >= 0) {
        final msg = awareness.isLowBattery
            ? 'ব্যাটারি মাত্র ${awareness.batteryLevel}%! চার্জার লাগাও না হলে আমি অফ হয়ে যাব!'
            : 'এখন তোমার ফোনের ব্যাটারি ${awareness.batteryLevel}%${awareness.isCharging ? " (চার্জ হচ্ছে)" : ""}। একদম ঠিক আছে!';
        return GeminiTurnResult(
          reply: msg,
          mood: awareness.isLowBattery ? AssistantMood.worried : AssistantMood.calm,
          usedDemoMode: true,
        );
      }
      return const GeminiTurnResult(
        reply: 'এই ডিভাইসে ব্যাটারি পার্সেন্টেজ রিড করা যাচ্ছে না, তবে Android ফোনে রিয়েল-টাইম দেখাবে।',
        mood: AssistantMood.curious,
        usedDemoMode: true,
      );
    }

    if (lower.contains('ঘুম') || lower.contains('sleep') || lower.contains('রাত') || awareness.isLateNight) {
      return GeminiTurnResult(
        reply:
            'এখন ${awareness.periodBn} (${awareness.timeLabelBn}), $userName। বেশি রাত জেগো না—একটু চোখ বন্ধ করে রেস্ট নাও, আমি এখানেই আছি।',
        mood: AssistantMood.caring,
        usedDemoMode: true,
      );
    }

    if (lower.contains('মন খারাপ') || lower.contains('sad') || lower.contains('ক্লান্ত') || lower.contains('tired')) {
      return GeminiTurnResult(
        reply:
            'আরে $userName, মন খারাপ করে থেকো না। আমি আছি তোমার সাথে—এক গ্লাস পানি খাও, আর চাইলে আমাকে বলো কী হয়েছে।',
        mood: AssistantMood.caring,
        usedDemoMode: true,
      );
    }

    if (lower.contains('মেমোরি') || lower.contains('মনে আছে') || lower.contains('memory')) {
      if (memories.isEmpty) {
        return const GeminiTurnResult(
          reply: 'এখনো তেমন কিছু সেভ করা নেই। তোমার নাম, পছন্দ বা অভ্যাসের কথা বলো—আমি সব মনে রাখব!',
          mood: AssistantMood.curious,
          usedDemoMode: true,
        );
      }
      return GeminiTurnResult(
        reply: 'আমার কাছে তোমার ${memories.length} টা মেমোরি সেভ আছে। যেমন: "${memories.first.text}"।',
        mood: AssistantMood.happy,
        usedDemoMode: true,
      );
    }

    if (lower.contains('হাই') || lower.contains('হ্যালো') || lower.contains('hi') || lower.contains('hello')) {
      return GeminiTurnResult(
        reply: character.greetingBn,
        mood: AssistantMood.happy,
        usedDemoMode: true,
      );
    }

    if (character.id == 'jarvis') {
      return GeminiTurnResult(
        reply:
            'ডেমো মোডে আছি, $userName। আপনার ${pendingTasks.length} টি পেন্ডিং কাজ আছে। ফুল Gemini ব্রেইন অ্যাক্টিভ করতে Settings-এ API Key যোগ করুন।',
        mood: AssistantMood.curious,
        usedDemoMode: true,
      );
    }

    return GeminiTurnResult(
      reply:
          'আমি শুনছি $userName! এখন ডেমো মোডে আছি—Settings-এ তোমার ফ্রি Gemini API Key বসালে আমি বাংলা+ইংরেজিতে যেকোনো প্রশ্নের একদম ন্যাচারাল উত্তর দিতে পারব।',
      mood: AssistantMood.calm,
      usedDemoMode: true,
    );
  }
}
