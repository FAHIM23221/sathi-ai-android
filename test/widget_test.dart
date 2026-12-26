import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:sathi_ai/models/models.dart';
import 'package:sathi_ai/services/gemini_service.dart';
import 'package:sathi_ai/services/voice_service.dart';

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

  test('VoiceService wraps raw PCM in WAV header and preserves existing RIFF WAV', () {
    final rawPcm = Uint8List.fromList([0, 0, 1, 0, 2, 0]);
    final wrapped = VoiceService.ensureWavBytesForTest(rawPcm, 'audio/L16;rate=24000');
    expect(wrapped.length, 44 + rawPcm.length);
    // "RIFF"
    expect(wrapped.sublist(0, 4), [0x52, 0x49, 0x46, 0x46]);
    // "WAVE"
    expect(wrapped.sublist(8, 12), [0x57, 0x41, 0x56, 0x45]);

    // Passing already-wrapped WAV must NOT double-wrap
    final untouched = VoiceService.ensureWavBytesForTest(wrapped, 'audio/wav');
    expect(untouched.length, wrapped.length);
  });
}
