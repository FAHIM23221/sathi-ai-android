import 'package:flutter_test/flutter_test.dart';
import 'package:sathi_ai/models/models.dart';
import 'package:sathi_ai/services/gemini_service.dart';

void main() {
  test('GeminiService demo mode extracts Bangla tasks and memories', () async {
    final service = GeminiService();
    final awareness = DeviceAwarenessSnapshot(
      batteryLevel: 82,
      isCharging: false,
      timeLabelBn: '8:30 PM',
      periodBn: 'রাত',
      now: DateTime(2026, 12, 25, 20, 30),
    );

    final memRes = await service.respond(
      apiKey: '',
      model: 'gemini-3.5-flash-lite',
      character: CharacterPersona.defaults.first,
      userName: 'ফাহিম',
      history: const [],
      userMessage: 'আমার নাম ফাহিম',
      memories: const [],
      pendingTasks: const [],
      awareness: awareness,
    );
    expect(memRes.newMemories, isNotEmpty);

    final taskRes = await service.respond(
      apiKey: '',
      model: 'gemini-3.5-flash-lite',
      character: CharacterPersona.defaults.first,
      userName: 'ফাহিম',
      history: const [],
      userMessage: 'রিমাইন্ডার দাও পানি খাওয়া',
      memories: const [],
      pendingTasks: const [],
      awareness: awareness,
    );
    expect(taskRes.newTasks, isNotEmpty);
  });
}
