import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/models.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttInitialized = false;
  bool _ttsInitialized = false;

  ValueChanged<bool>? onSpeakingChanged;
  ValueChanged<bool>? onListeningChanged;
  ValueChanged<double>? onSoundLevel;

  Future<void> initTts() async {
    if (_ttsInitialized) return;
    _ttsInitialized = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() => onSpeakingChanged?.call(true));
      _tts.setCompletionHandler(() => onSpeakingChanged?.call(false));
      _tts.setCancelHandler(() => onSpeakingChanged?.call(false));
      _tts.setErrorHandler((_) => onSpeakingChanged?.call(false));
    } catch (_) {
      // Safe no-op on unsupported test environments
    }
  }

  Future<void> speak(
    String text, {
    required CharacterPersona character,
    required String locale,
  }) async {
    await initTts();
    final cleaned = text
        .replaceAll(RegExp(r'[*_`#]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return;

    final ttsLang = _resolveTtsLanguage(cleaned, locale);
    try {
      await _tts.stop();
      await _tts.setLanguage(ttsLang);
      await _tts.setPitch(character.voicePitch.clamp(0.5, 1.8));
      await _tts.setSpeechRate(character.voiceRate.clamp(0.25, 0.9));
      await _tts.speak(cleaned);
    } catch (_) {
      onSpeakingChanged?.call(false);
    }
  }

  String _resolveTtsLanguage(String text, String preferredLocale) {
    final hasBengali = RegExp(r'[\u0980-\u09FF]').hasMatch(text);
    if (hasBengali) {
      if (preferredLocale.startsWith('bn')) {
        return preferredLocale.replaceAll('_', '-');
      }
      return 'bn-BD';
    }
    return preferredLocale.replaceAll('_', '-');
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    onSpeakingChanged?.call(false);
  }

  Future<bool> startListening({
    required String locale,
    required void Function(String recognized, bool isFinal) onResult,
  }) async {
    try {
      if (!_sttInitialized) {
        _sttInitialized = await _stt.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              onListeningChanged?.call(false);
              onSoundLevel?.call(0);
            }
          },
          onError: (_) {
            onListeningChanged?.call(false);
            onSoundLevel?.call(0);
          },
        );
      }
      if (!_sttInitialized) return false;

      onListeningChanged?.call(true);
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: locale,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
        ),
        onSoundLevelChange: (level) {
          final normalized = ((level + 2) / 12).clamp(0.0, 1.0);
          onSoundLevel?.call(normalized);
        },
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
      return true;
    } catch (_) {
      onListeningChanged?.call(false);
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
    onListeningChanged?.call(false);
    onSoundLevel?.call(0);
  }

  void dispose() {
    _tts.stop();
    _stt.stop();
  }
}
