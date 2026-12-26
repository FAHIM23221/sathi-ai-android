import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:sathi_ai/models/models.dart';
import 'package:sathi_ai/services/briefing_service.dart';
import 'package:sathi_ai/services/device_action_service.dart';
import 'package:sathi_ai/services/gemini_service.dart';
import 'package:sathi_ai/services/routine_service.dart';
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
    expect(wrapped.sublist(0, 4), [0x52, 0x49, 0x46, 0x46]);
    expect(wrapped.sublist(8, 12), [0x57, 0x41, 0x56, 0x45]);

    final untouched = VoiceService.ensureWavBytesForTest(wrapped, 'audio/wav');
    expect(untouched.length, wrapped.length);
  });

  test('DeviceActionService detects camera, torch, and app launch commands in EN and BN', () {
    final actions = DeviceActionService();
    expect(actions.detectLocalCommand('open camera')?.type, 'open_camera');
    expect(actions.detectLocalCommand('ক্যামেরা খোলো')?.type, 'open_camera');
    expect(actions.detectLocalCommand('torch on')?.type, 'torch_on');
    expect(actions.detectLocalCommand('টর্চ বন্ধ করো')?.type, 'torch_off');
    expect(actions.detectLocalCommand('open whatsapp')?.type, 'open_app');
    expect(actions.detectLocalCommand('open whatsapp')?.target, 'whatsapp');
    expect(actions.detectLocalCommand('ইউটিউব খোলো')?.type, 'open_app');
    expect(actions.detectLocalCommand('ইউটিউব খোলো')?.target, 'ইউটিউব');
  });

  test('SmartRoutine detects BN/EN voice triggers and formats BD briefing', () {
    expect(SmartRoutine.detectFromText('গুড মর্নিং'), RoutineId.goodMorning);
    expect(SmartRoutine.detectFromText('good night'), RoutineId.goodNight);
    expect(SmartRoutine.detectFromText('পড়তে বসছি'), RoutineId.studyFocus);

    final briefing = DailyBriefingData(
      city: BdCity.cities.first,
      weather: const WeatherSummary(
        cityBn: 'ঢাকা',
        tempC: 24,
        rainChance: 10,
        conditionBn: 'পরিষ্কার আকাশ',
      ),
      prayerTimes: const PrayerTimesSummary(
        fajr: '5:18 AM',
        dhuhr: '12:00 PM',
        asr: '3:42 PM',
        maghrib: '5:21 PM',
        isha: '6:40 PM',
      ),
      fetchedAt: DateTime(2026, 12, 26),
    );
    final spoken = briefing.toSpokenSummaryBn('ফাহিম', 2);
    expect(spoken, contains('ঢাকা'));
    expect(spoken, contains('ফজর'));
    expect(spoken, contains('2'));
  });
}
