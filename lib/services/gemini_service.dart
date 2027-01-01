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

class GeminiExpenseDraft {
  const GeminiExpenseDraft({
    required this.title,
    required this.amount,
    this.category = 'সাধারণ',
    this.isIncome = false,
  });

  final String title;
  final double amount;
  final String category;
  final bool isIncome;
}

class GeminiTurnResult {
  const GeminiTurnResult({
    required this.reply,
    required this.mood,
    this.userTranscript,
    this.newMemories = const [],
    this.newTasks = const [],
    this.newExpenses = const [],
    this.searchQuery,
    this.action,
    this.usedDemoMode = false,
  });

  final String reply;
  final AssistantMood mood;
  final String? userTranscript;
  final List<GeminiMemoryDraft> newMemories;
  final List<GeminiTaskDraft> newTasks;
  final List<GeminiExpenseDraft> newExpenses;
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
    String? audioBase64,
    String audioMimeType = 'audio/mp4',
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
    if (audioBase64 != null && audioBase64.isNotEmpty) {
      userParts.add({
        'inlineData': {
          'mimeType': audioMimeType,
          'data': audioBase64,
        },
      });
    }
    userParts.add({
      'text': userMessage.trim().isNotEmpty
          ? userMessage.trim()
          : (audioBase64 != null && audioBase64.isNotEmpty
              ? 'ইউজার এই অডিওতে বাংলা বা ইংরেজিতে যা বলেছেন তা শুনে স্বাভাবিক বাংলা+ইংরেজিতে উত্তর দাও এবং "user_transcript"-এ ঠিক যা বলা হয়েছে তা লেখো।'
              : 'এই ছবিটা দেখে আমাকে বাংলায় বলো এতে কী দেখছো।'),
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
- YOU HAVE REAL ANDROID PHONE CONTROL! When the user asks to:
  * open camera, gallery, settings, display/brightness, wifi, flashlight/torch
  * open camera and click a photo ("take_photo") or start recording video ("start_video") or stop recording ("stop_video")
  * adjust volume ("volume_up/down/mute/unmute/set%") or play/pause/next/prev music
  * skip/seek a video forward or backward by N seconds (e.g. "১০ সেকেন্ড কাটো/আগে/সামনে", "10s rewind") -> "media_seek_forward" / "media_seek_backward" with "seconds": N
  * open YouTube and PLAY a specific video/song ("youtube_play" with exact song/video name in "target")
  * search inside YouTube ("youtube"), Google ("web_search"), Maps ("maps"), or inside a search bar / specific app like Facebook/WhatsApp/Play Store/current app ("search_in_app" with "target": query, optional "app": app name or null for current app)
  * set alarm, set timer, open an installed app, call a number
  ACTUALLY return the matching "action" object AND confirm warmly in your reply (NEVER say "I cannot click photo or seek video directly"!).
- EXPENSE & INCOME TRACKING: Whenever the user mentions spending or earning money (e.g. "আজকে ১৫০ টাকা রিকশা", "300 tk lunch", "৫০০ টাকা আয়"), extract it into "new_expenses" (with BDT amount as number, short Bangla/English title, category like খাবার/যাতায়াত/কেনাকাটা/বিল/আয়/সাধারণ, and isIncome true/false).
- If the user sent AUDIO, transcribe their exact spoken words (Bangla/English mix) into "user_transcript".

OUTPUT FORMAT (STRICT JSON ONLY):
Return a single JSON object with these keys:
{
  "user_transcript": "exact words spoken if audio was sent, else null",
  "reply": "Your spoken response to the user in Bangla + light English mix",
  "mood": "one of: calm | happy | caring | curious | worried",
  "new_memories": [{"text": "short durable fact in Bangla/English", "category": "user|habit|people|preference|event"}],
  "new_tasks": [{"title": "actionable task", "dueLabel": "optional time/day label or null"}],
  "new_expenses": [{"title": "short label", "amount": 150, "category": "খাবার|যাতায়াত|কেনাকাটা|বিল|আয়|সাধারণ", "isIncome": false}],
  "search_query": "optional short web search query ONLY if user explicitly asks to search Google/web, else null",
  "action": {
    "type": "open_camera | take_photo | start_video | stop_video | open_gallery | open_app | set_alarm | set_timer | torch_on | torch_off | open_settings | open_display | open_wifi | volume_up | volume_down | volume_mute | volume_unmute | volume_set | media_pause | media_play | media_next | media_prev | media_seek_forward | media_seek_backward | youtube_play | youtube | search_in_app | dial | maps | web_search",
    "target": "video name / search query / app name / phone number / alarm label or null",
    "app": "optional app name for search_in_app (e.g. youtube, facebook, whatsapp, play store) or null for currently open app",
    "hour": 7,
    "minute": 30,
    "seconds": 10
  }
}
For volume_set put the percentage (0-100) inside "seconds".
For media_seek_forward / media_seek_backward put seconds to skip (default 10) inside "seconds".
Set "action" to null if no phone action was requested.
Do not include new_memories unless the user actually shared a new personal fact, habit, person, preference, or event.
Do not include new_tasks unless the user asked to add/remind a task or plan something actionable.
Do not include new_expenses unless the user actually mentioned a spent/earned money amount.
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
      final userTranscript = (json['user_transcript'] as String?)?.trim();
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
      final newExpenses = <GeminiExpenseDraft>[];
      final rawExpenses = json['new_expenses'];
      if (rawExpenses is List) {
        for (final item in rawExpenses) {
          if (item is Map<String, dynamic>) {
            final title = (item['title'] as String?)?.trim() ?? '';
            final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
            if (amount > 0) {
              newExpenses.add(GeminiExpenseDraft(
                title: title.isEmpty ? 'খরচ' : title,
                amount: amount,
                category: (item['category'] as String?)?.trim().isNotEmpty == true
                    ? (item['category'] as String).trim()
                    : 'সাধারণ',
                isIncome: item['isIncome'] as bool? ?? false,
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
        userTranscript: (userTranscript != null && userTranscript.isNotEmpty && userTranscript != 'null')
            ? userTranscript
            : null,
        newMemories: newMemories,
        newTasks: newTasks,
        newExpenses: newExpenses,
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
    final newExpenses = <GeminiExpenseDraft>[];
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
        'take_photo' => 'ক্যামেরা খুলে ছবি তুলে দিচ্ছি!',
        'start_video' => 'ভিডিও ক্যামেরা খুলে রেকর্ডিং শুরু করছি!',
        'stop_video' => 'ভিডিও রেকর্ডিং বন্ধ করে দিচ্ছি!',
        'open_gallery' => 'গ্যালারি খুলে দিচ্ছি!',
        'open_settings' => 'ফোনের Settings খুলে দিচ্ছি!',
        'open_display' => 'Display ও ব্রাইটনেস সেটিংস খুলে দিচ্ছি!',
        'open_wifi' => 'ইন্টারনেট প্যানেল খুলে দিচ্ছি!',
        'torch_on' => 'টর্চ জ্বালিয়ে দিলাম!',
        'torch_off' => 'টর্চ বন্ধ করে দিলাম!',
        'volume_up' => 'ভলিউম একটু বাড়িয়ে দিলাম!',
        'volume_down' => 'ভলিউম একটু কমিয়ে দিলাম!',
        'volume_mute' => 'সাউন্ড মিউট করে দিলাম!',
        'volume_unmute' => 'সাউন্ড আবার চালু করে দিলাম!',
        'volume_set' => 'ভলিউম ${localAction.seconds ?? 50}% করে দিলাম!',
        'media_pause' => 'গান বা ভিডিও পজ করে দিলাম!',
        'media_play' => 'গান বা ভিডিও আবার চালু করছি!',
        'media_next' => 'পরের ট্র্যাকে যাচ্ছি!',
        'media_prev' => 'আগের ট্র্যাকে ফিরছি!',
        'media_seek_forward' => 'ভিডিও ${localAction.seconds ?? 10} সেকেন্ড সামনে বাড়িয়ে দিচ্ছি!',
        'media_seek_backward' => 'ভিডিও ${localAction.seconds ?? 10} সেকেন্ড পিছিয়ে দিচ্ছি!',
        'youtube_play' => 'YouTube-এ "${localAction.target ?? "ভিডিও"}" চালু করে দিচ্ছি!',
        'youtube' => 'YouTube-এ "${localAction.target ?? ""}" সার্চ করে দিচ্ছি!',
        'search_in_app' => '${localAction.app?.isNotEmpty == true ? "${localAction.app}-এ " : ""}সার্চ বারে "${localAction.target ?? ""}" খুঁজে দিচ্ছি!',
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

    // Simple local BDT expense/income extraction for demo mode
    final normalizedDigits = userMessage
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
    final expenseMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:টাকা|tk|taka|bdt|৳)',
      caseSensitive: false,
    ).firstMatch(normalizedDigits);
    if (expenseMatch != null) {
      final amount = double.tryParse(expenseMatch.group(1) ?? '') ?? 0;
      if (amount > 0) {
        final isIncome = lower.contains('আয়') ||
            lower.contains('ইনকাম') ||
            lower.contains('বেতন') ||
            lower.contains('income') ||
            lower.contains('salary') ||
            lower.contains('পেলাম');
        final cleanTitle = userMessage
            .replaceAll(RegExp(r'[০-৯\d]+(?:\.\d+)?\s*(?:টাকা|tk|taka|bdt|৳)', caseSensitive: false), '')
            .replaceAll(RegExp(r'(আজকে|আজ|খরচ|আয়|দিলাম|কিনলাম|হয়েছে|হলো|পেলাম)', caseSensitive: false), '')
            .trim();
        final title = cleanTitle.isEmpty ? (isIncome ? 'আয়' : 'খরচ') : cleanTitle;
        newExpenses.add(GeminiExpenseDraft(
          title: title,
          amount: amount,
          category: isIncome ? 'আয়' : 'সাধারণ',
          isIncome: isIncome,
        ));
        return GeminiTurnResult(
          reply: isIncome
              ? 'দারুণ! ৳${amount.toStringAsFixed(0)} ($title) তোমার আয়ের হিসাবে লিখে রেখেছি।'
              : 'হিসাব রেখে দিয়েছি! ৳${amount.toStringAsFixed(0)} ($title) Skills ট্যাবের খরচ লিস্টে যোগ হয়েছে।',
          mood: AssistantMood.happy,
          newExpenses: newExpenses,
          usedDemoMode: true,
        );
      }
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
