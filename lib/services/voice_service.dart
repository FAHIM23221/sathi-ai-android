import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/models.dart';
import 'device_action_service.dart';

class VoiceSpeakResult {
  const VoiceSpeakResult({required this.usedNeural, this.noticeBn});
  final bool usedNeural;
  final String? noticeBn;
}

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  bool _sttInitialized = false;
  bool _ttsInitialized = false;
  bool _speechLocked = false;
  bool _isCurrentlyPlaying = false;
  Timer? _pulseTimer;
  double _pulsePhase = 0.0;

  ValueChanged<bool>? onSpeakingChanged;
  ValueChanged<bool>? onListeningChanged;
  ValueChanged<double>? onSoundLevel;
  VoidCallback? onListenEnded;
  ValueChanged<String>? onListenError;

  bool get isSpeechActive => _stt.isListening;
  bool get isSpeechLocked => _speechLocked || _isCurrentlyPlaying;

  Future<void> initTts() async {
    if (_ttsInitialized) return;
    _ttsInitialized = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() => _emitSpeaking(true));
      _tts.setCompletionHandler(() {
        _speechLocked = false;
        _emitSpeaking(false);
      });
      _tts.setCancelHandler(() {
        _speechLocked = false;
        _emitSpeaking(false);
      });
      _tts.setErrorHandler((_) {
        _speechLocked = false;
        _emitSpeaking(false);
      });
    } catch (_) {
      // Safe no-op on unsupported test environments
    }

    try {
      // Force HD A2DP Media audio routing on Android (never Bluetooth SCO/call mode!)
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      await _player.setPlayerMode(PlayerMode.mediaPlayer);
      await _player.setVolume(1.0);
      _player.onPlayerStateChanged.listen((state) {
        if (state == PlayerState.playing) {
          _emitSpeaking(true);
        } else if (state == PlayerState.completed) {
          _speechLocked = false;
          _emitSpeaking(false);
        } else if (state == PlayerState.stopped || state == PlayerState.paused) {
          if (!_speechLocked) {
            _emitSpeaking(false);
          }
        }
      });
    } catch (_) {}
  }

  void _emitSpeaking(bool speaking) {
    _isCurrentlyPlaying = speaking;
    onSpeakingChanged?.call(speaking);
    if (speaking) {
      _pulseTimer?.cancel();
      _pulseTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
        _pulsePhase += 0.45;
        final lvl = 0.35 + 0.5 * ((math.sin(_pulsePhase) + 1) / 2);
        onSoundLevel?.call(lvl);
      });
    } else {
      _pulseTimer?.cancel();
      _pulseTimer = null;
      onSoundLevel?.call(0.0);
    }
  }

  Future<VoiceSpeakResult> speak(
    String text, {
    required CharacterPersona character,
    required String locale,
    required AssistantMood mood,
    required String apiKey,
    required bool useGeminiNeuralVoice,
    required String ttsModel,
    required String voiceOverride,
    bool isLateNight = false,
  }) async {
    await initTts();
    // Lock speech IMMEDIATELY before stopping STT or calling HTTP so the
    // background recognizer never races in and switches Bluetooth to SCO call mode.
    _speechLocked = true;
    try {
      await _stopInternalPlayback();
      // Fully release SpeechRecognizer so Android routes TTS over crystal-clear HD A2DP
      await stopListening(unmuteBeep: false);
      await Future<void>.delayed(const Duration(milliseconds: 160));

      final cleaned = text
          .replaceAll(RegExp(r'[*_`#]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (cleaned.isEmpty) {
        _speechLocked = false;
        _emitSpeaking(false);
        return const VoiceSpeakResult(usedNeural: false);
      }

      final cleanKey = apiKey.trim();
      if (useGeminiNeuralVoice && cleanKey.isNotEmpty) {
        final voiceName = voiceOverride.trim().isNotEmpty
            ? voiceOverride.trim()
            : character.geminiVoiceName;
        final style = _buildEmotionStyle(character, mood, isLateNight: isLateNight);
        final preferredModel =
            ttsModel.trim().isEmpty ? 'gemini-3.8-flash-lite-tts' : ttsModel.trim();
        final neuralError = await _playGeminiNeuralAudio(
          text: cleaned,
          apiKey: cleanKey,
          ttsModel: preferredModel,
          voiceName: voiceName,
          style: style,
        );
        if (neuralError == null) {
          return const VoiceSpeakResult(usedNeural: true);
        }
        await _speakFallbackSystemTts(cleaned, character: character, locale: locale);
        return VoiceSpeakResult(
          usedNeural: false,
          noticeBn: 'AI ভয়েস ব্যর্থ ($neuralError)—সিস্টেম ভয়েস চলছে।',
        );
      }

      await _speakFallbackSystemTts(cleaned, character: character, locale: locale);
      return VoiceSpeakResult(
        usedNeural: false,
        noticeBn: (useGeminiNeuralVoice && cleanKey.isEmpty)
            ? 'Stonic-এর মতো ন্যাচারাল ভয়েস পেতে SETTING-এ Gemini API Key দিন।'
            : null,
      );
    } catch (_) {
      _speechLocked = false;
      _emitSpeaking(false);
      return const VoiceSpeakResult(usedNeural: false);
    }
  }

  String _buildEmotionStyle(
    CharacterPersona character,
    AssistantMood mood, {
    required bool isLateNight,
  }) {
    final moodTone = switch (mood) {
      AssistantMood.happy => 'Speak with gentle happiness, smiling warmth, and lively natural rhythm.',
      AssistantMood.caring => 'Speak softly, tenderly, and empathetically with caring emotional warmth.',
      AssistantMood.worried => 'Speak with genuine concern, slightly urgent yet caring tone.',
      AssistantMood.curious => 'Speak with light curiosity and playful conversational intrigue.',
      _ => 'Speak calmly, smoothly, and naturally like a close real person.',
    };
    final nightTone = isLateNight
        ? ' It is late at night, so keep the voice slightly softer, quieter, and cozy.'
        : '';
    return '${character.geminiVoiceStyle}. $moodTone$nightTone';
  }

  /// Synthesizes natural expressive audio via Gemini 3.8 TTS and plays it.
  /// Returns `null` on success, or a short error message on failure.
  Future<String?> _playGeminiNeuralAudio({
    required String text,
    required String apiKey,
    required String ttsModel,
    required String voiceName,
    required String style,
  }) async {
    // Strictly try user's chosen model twice first, then fall back cleanly
    final ttsCandidates = <String>[
      ttsModel,
      ttsModel,
      if (ttsModel != 'gemini-3.8-flash-lite-tts') 'gemini-3.8-flash-lite-tts',
      if (ttsModel != 'gemini-3.8-flash-tts') 'gemini-3.8-flash-tts',
    ];

    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text': text,
              'speechMetadata': {
                'style': style,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          'voiceConfig': {
            'prebuiltVoiceConfig': {
              'voiceName': voiceName,
            },
          },
        },
      },
    };

    String lastErr = 'নেটওয়ার্ক ত্রুটি';
    for (int i = 0; i < ttsCandidates.length; i++) {
      final candidate = ttsCandidates[i];
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$candidate:generateContent?key=$apiKey',
      );
      try {
        final resp = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 25));

        if (resp.statusCode != 200) {
          String err = 'HTTP ${resp.statusCode}';
          try {
            final parsed = jsonDecode(resp.body) as Map<String, dynamic>;
            err = (parsed['error']?['message'] as String?) ?? err;
          } catch (_) {}
          lastErr = err.length > 70 ? err.substring(0, 70) : err;
          final transient = resp.statusCode == 429 ||
              resp.statusCode == 503 ||
              resp.statusCode == 500 ||
              err.toLowerCase().contains('high demand');
          if (!transient) return lastErr;
          if (i < ttsCandidates.length - 1) {
            await Future<void>.delayed(const Duration(milliseconds: 350));
          }
          continue;
        }

        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final candidates = json['candidates'] as List<dynamic>? ?? [];
        if (candidates.isEmpty) return 'অডিও পাওয়া যায়নি';

        final parts = (candidates.first['content']?['parts'] as List<dynamic>?) ?? [];
        Map<String, dynamic>? inlineData;
        for (final p in parts) {
          if (p is Map<String, dynamic> && p['inlineData'] is Map<String, dynamic>) {
            inlineData = p['inlineData'] as Map<String, dynamic>;
            break;
          }
        }
        if (inlineData == null) return 'অডিও ডাটা খালি';

        final b64 = inlineData['data'] as String? ?? '';
        if (b64.isEmpty) return 'অডিও ডাটা খালি';
        final mime = (inlineData['mimeType'] as String? ?? '').toLowerCase();
        final rawBytes = base64Decode(b64);

        final wavBytes = _ensureWavBytes(rawBytes, mime);

        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/sathi_tts_latest.wav');
        await file.writeAsBytes(wavBytes, flush: true);

        // Mark playing immediately and await start cleanly
        _emitSpeaking(true);
        await _player.play(DeviceFileSource(file.path));
        return null;
      } catch (_) {
        lastErr = 'নেটওয়ার্ক ত্রুটি';
      }
    }
    return lastErr;
  }

  /// Wraps raw PCM bytes in a 44-byte RIFF WAV header ONLY if no RIFF header is present.
  static Uint8List ensureWavBytesForTest(Uint8List bytes, String mimeType) =>
      _ensureWavBytes(bytes, mimeType);

  static Uint8List _ensureWavBytes(Uint8List bytes, String mimeType) {
    final hasRiffHeader = bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x41 &&
        bytes[10] == 0x56 &&
        bytes[11] == 0x45;

    if (hasRiffHeader || mimeType.contains('wav')) {
      return bytes;
    }

    int sampleRate = 24000;
    final rateMatch = RegExp(r'rate=(\d+)').firstMatch(mimeType);
    if (rateMatch != null) {
      sampleRate = int.tryParse(rateMatch.group(1) ?? '') ?? 24000;
    }

    const numChannels = 1;
    const bitsPerSample = 16;
    final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
    const blockAlign = numChannels * (bitsPerSample ~/ 8);
    final dataLen = bytes.length;

    final header = ByteData(44);
    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, 36 + dataLen, Endian.little);
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6D);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, numChannels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    header.setUint8(36, 0x64);
    header.setUint8(37, 0x61);
    header.setUint8(38, 0x74);
    header.setUint8(39, 0x61);
    header.setUint32(40, dataLen, Endian.little);

    final out = Uint8List(44 + dataLen);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataLen, bytes);
    return out;
  }

  Future<void> _speakFallbackSystemTts(
    String cleaned, {
    required CharacterPersona character,
    required String locale,
  }) async {
    final ttsLang = _resolveTtsLanguage(cleaned, locale);
    try {
      await _tts.stop();
      await _tts.setLanguage(ttsLang);
      await _tts.setPitch(character.voicePitch.clamp(0.5, 1.8));
      await _tts.setSpeechRate(character.voiceRate.clamp(0.25, 0.9));
      await _tts.speak(cleaned);
    } catch (_) {
      _speechLocked = false;
      _emitSpeaking(false);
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

  Future<void> _stopInternalPlayback() async {
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> stopSpeaking() async {
    _speechLocked = false;
    await _stopInternalPlayback();
    _emitSpeaking(false);
  }

  Future<bool> startListening({
    required String locale,
    required void Function(String recognized, bool isFinal) onResult,
    bool muteBeep = true,
  }) async {
    // NEVER open SpeechRecognizer while AI voice is preparing or playing!
    if (_speechLocked || _isCurrentlyPlaying) return false;

    try {
      if (muteBeep) {
        await DeviceActionService.setBeepMuted(true);
      }

      if (!_sttInitialized) {
        _sttInitialized = await _stt.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              onListeningChanged?.call(false);
              onSoundLevel?.call(0);
              onListenEnded?.call();
            }
          },
          onError: (err) {
            onListeningChanged?.call(false);
            onSoundLevel?.call(0);
            onListenError?.call(err.errorMsg);
          },
        );
      }
      if (!_sttInitialized) return false;

      if (_speechLocked || _isCurrentlyPlaying) return false;
      if (_stt.isListening) return true;

      onListeningChanged?.call(true);
      await _stt.listen(
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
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
      onListenError?.call('error_exception');
      return false;
    }
  }

  Future<void> stopListening({bool unmuteBeep = false}) async {
    try {
      if (_stt.isListening) {
        await _stt.stop();
      }
    } catch (_) {}
    onListeningChanged?.call(false);
    onSoundLevel?.call(0);
    if (unmuteBeep) {
      await DeviceActionService.setBeepMuted(false);
    }
  }

  Future<void> restoreSystemAudio() => DeviceActionService.setBeepMuted(false);

  void dispose() {
    _speechLocked = false;
    _pulseTimer?.cancel();
    _player.dispose();
    _tts.stop();
    _stt.stop();
    DeviceActionService.setBeepMuted(false);
  }
}
