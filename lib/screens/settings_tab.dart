import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/assistant_controller.dart';
import '../services/briefing_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/device_action_service.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key, required this.controller});
  final AssistantController controller;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> with WidgetsBindingObserver {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _sbUrlCtrl;
  late final TextEditingController _sbKeyCtrl;

  bool _hideKey = true;
  bool _testing = false;
  bool _accessibilityEnabled = false;
  String? _testMessage;
  bool _testOk = false;
  String? _syncMessage;

  static const _modelPresets = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-helium',
    'gemini-2.5-flash-lite',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final s = widget.controller.settings;
    _nameCtrl = TextEditingController(text: s.userName);
    _apiKeyCtrl = TextEditingController(text: widget.controller.geminiApiKey);
    _modelCtrl = TextEditingController(text: s.geminiModel);
    _sbUrlCtrl = TextEditingController(text: s.supabaseUrl);
    _sbKeyCtrl = TextEditingController(text: s.supabaseAnonKey);
    _refreshAccessibilityStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAccessibilityStatus();
    }
  }

  Future<void> _refreshAccessibilityStatus() async {
    final enabled = await DeviceActionService.isAccessibilityEnabled();
    if (!mounted) return;
    setState(() => _accessibilityEnabled = enabled);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _sbUrlCtrl.dispose();
    _sbKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    final c = widget.controller;
    await c.saveGeminiApiKey(_apiKeyCtrl.text);
    await c.updateSettings(
      c.settings.copyWith(
        userName: _nameCtrl.text.trim().isEmpty ? 'বন্ধু' : _nameCtrl.text.trim(),
        geminiModel: _modelCtrl.text.trim().isEmpty ? 'gemini-3.5-flash-lite' : _modelCtrl.text.trim(),
        supabaseUrl: _sbUrlCtrl.text.trim(),
        supabaseAnonKey: _sbKeyCtrl.text.trim(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('সেটিংস সেভ করা হয়েছে!')),
    );
  }

  Future<void> _testGemini() async {
    await _saveAll();
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    final (ok, msg) = await widget.controller.testGeminiConnection();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = ok;
      _testMessage = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final accent = c.activeCharacter.accentColor;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        const Text(
          'সেটিংস',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(
          'Gemini API Key, ভয়েস এবং ক্লাউড ব্যাকআপ কনফিগার করুন',
          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
        ),
        const SizedBox(height: 16),

        // User Profile
        _SectionCard(
          title: 'আপনার পরিচয়',
          icon: Icons.person_outline_rounded,
          accent: accent,
          children: [
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('আপনাকে কী নামে ডাকবে? (যেমন: ফাহিম)'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Gemini Brain Config
        _SectionCard(
          title: 'Gemini AI কানেকশন',
          icon: Icons.auto_awesome_rounded,
          accent: accent,
          children: [
            Text(
              'Google AI Studio থেকে ফ্রি API Key নিয়ে নিচে বসালে ফুল বাংলা+ইংরেজি AI ও ক্যামেরা ভিশন চালু হবে।',
              style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.62)),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => c.openUrl('https://aistudio.google.com/apikey'),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('API Key নিন (aistudio.google.com)'),
              ),
            ),
            TextField(
              controller: _apiKeyCtrl,
              obscureText: _hideKey,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('AIza...').copyWith(
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hideKey = !_hideKey),
                  icon: Icon(
                    _hideKey ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: Colors.white54,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _modelCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('মডেল নাম (যেমন: gemini-3.5-flash-lite)'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _modelPresets
                  .map((m) => ActionChip(
                        label: Text(m, style: const TextStyle(fontSize: 11, color: Colors.white)),
                        backgroundColor: const Color(0xFF1A2440),
                        side: BorderSide(color: accent.withValues(alpha: 0.3)),
                        onPressed: () => setState(() => _modelCtrl.text = m),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saveAll,
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: const Text('সেভ করুন'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _testing ? null : _testGemini,
                    icon: _testing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('টেস্ট করুন'),
                  ),
                ),
              ],
            ),
            if (_testMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _testMessage!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: _testOk ? const Color(0xFF34D399) : const Color(0xFFF59E0B),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Voice & Awareness
        _SectionCard(
          title: 'ন্যাচারাল AI ভয়েস (Stonic স্টাইল)',
          icon: Icons.record_voice_over_rounded,
          accent: accent,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('অটো-ভয়েস উত্তর', style: TextStyle(color: Colors.white)),
              subtitle: const Text('উত্তর এলে নিজেই পড়ে শোনাবে', style: TextStyle(color: Colors.white54, fontSize: 12)),
              value: c.settings.autoSpeak,
              activeThumbColor: accent,
              onChanged: (v) => c.updateSettings(c.settings.copyWith(autoSpeak: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gemini Native Audio Mic (রিকমেন্ডেড)', style: TextStyle(color: Colors.white)),
              subtitle: const Text(
                'Android SpeechRecognizer ছাড়াই সরাসরি অডিও শুনে Banglish বুঝে — কোনো বীপ বা ব্লিঙ্কিং নেই। ১ ট্যাপে শুরু, ১ ট্যাপে পাঠানো (API Key থাকলে অটো চালু)।',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              value: c.settings.useNativeAudioMic,
              activeThumbColor: accent,
              onChanged: (v) => c.updateSettings(c.settings.copyWith(useNativeAudioMic: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('অলওয়েজ-অন মাইক্রোফোন (Beta)', style: TextStyle(color: Colors.white)),
              subtitle: const Text(
                'বন্ধ রাখলে ১-ট্যাপে স্থিরভাবে কথা বলবেন (রিকমেন্ডেড)। চালু করলে Android-এর সীমাবদ্ধতার কারণে মাঝে মাঝে মাইক ইন্ডিকেটর ব্লিঙ্ক করতে পারে।',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              value: c.settings.alwaysOnMic,
              activeThumbColor: accent,
              onChanged: (v) => c.setAlwaysOnMic(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gemini 3.8 Neural AI Voice', style: TextStyle(color: Colors.white)),
              subtitle: const Text(
                'রোবোটিক সিস্টেম TTS বাদ দিয়ে ইমোশনাল মানুষের মতো ভয়েস ব্যবহার করবে (একই Gemini API Key দিয়েই চলে)',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              value: c.settings.useGeminiNeuralVoice,
              activeThumbColor: accent,
              onChanged: (v) => c.updateSettings(c.settings.copyWith(useGeminiNeuralVoice: v)),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: c.settings.ttsModel,
              dropdownColor: const Color(0xFF1A2440),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: _inputDeco('TTS ভয়েস ইঞ্জিন'),
              items: const [
                DropdownMenuItem(
                  value: 'gemini-3.8-flash-lite-tts',
                  child: Text('Gemini 3.8 Flash-Lite TTS (দ্রুত • রিকমেন্ডেড)'),
                ),
                DropdownMenuItem(
                  value: 'gemini-3.8-flash-tts',
                  child: Text('Gemini 3.8 Flash TTS (স্টুডিও • সর্বোচ্চ ইমোশন)'),
                ),
              ],
              onChanged: (v) {
                if (v != null) c.updateSettings(c.settings.copyWith(ttsModel: v));
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: c.settings.geminiVoiceOverride,
              isExpanded: true,
              dropdownColor: const Color(0xFF1A2440),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: _inputDeco('AI ভয়েস বাছাই'),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text('Auto (${c.activeCharacter.geminiVoiceName} — ক্যারেক্টার অনুযায়ী)'),
                ),
                ...GeminiVoiceOption.presets.map(
                  (v) => DropdownMenuItem(
                    value: v.name,
                    child: Text(v.labelBn, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (v) {
                if (v != null) c.updateSettings(c.settings.copyWith(geminiVoiceOverride: v));
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await _saveAll();
                  final msg = await c.previewVoice();
                  if (!mounted || msg == null) return;
                  messenger.showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text('ভয়েস টেস্ট করুন (${c.activeVoiceName})'),
              ),
            ),
            const Divider(height: 22, color: Colors.white12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('প্রো-অ্যাক্টিভ কেয়ার', style: TextStyle(color: Colors.white)),
              subtitle: const Text('লো-ব্যাটারি ও গভীর রাতে খোঁজ নেবে', style: TextStyle(color: Colors.white54, fontSize: 12)),
              value: c.settings.proactiveAwareness,
              activeThumbColor: accent,
              onChanged: (v) => c.updateSettings(c.settings.copyWith(proactiveAwareness: v)),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: c.settings.voiceLocale,
              dropdownColor: const Color(0xFF1A2440),
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('মাইক ও ফলব্যাক ভাষা'),
              items: const [
                DropdownMenuItem(value: 'bn_BD', child: Text('বাংলা (বাংলাদেশ) - bn_BD')),
                DropdownMenuItem(value: 'bn_IN', child: Text('বাংলা (ভারত) - bn_IN')),
                DropdownMenuItem(value: 'en_US', child: Text('English (US) - en_US')),
              ],
              onChanged: (v) {
                if (v != null) c.updateSettings(c.settings.copyWith(voiceLocale: v));
              },
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Smart Automation (Android AccessibilityService)
        _SectionCard(
          title: 'স্মার্ট অটোমেশন (Accessibility)',
          icon: Icons.touch_app_rounded,
          accent: accent,
          children: [
            Row(
              children: [
                Icon(
                  _accessibilityEnabled ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                  size: 18,
                  color: _accessibilityEnabled ? const Color(0xFF34D399) : const Color(0xFFF59E0B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _accessibilityEnabled
                        ? 'চালু আছে — অটো ছবি/ভিডিও, ±১০ সেকেন্ড স্কিপ ও সার্চ বার কন্ট্রোল রেডি!'
                        : 'বন্ধ আছে — অটো ছবি ক্লিক, ভিডিও শুরু/বন্ধ, ±১০ সেকেন্ড স্কিপ ও অন্য অ্যাপের সার্চ বারে লেখার জন্য চালু করুন।',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: _accessibilityEnabled ? const Color(0xFF34D399) : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await DeviceActionService.openAccessibilitySettings();
                },
                icon: const Icon(Icons.settings_accessibility_rounded, size: 18),
                label: Text(
                  _accessibilityEnabled
                      ? 'Accessibility সেটিংস দেখুন'
                      : 'Settings থেকে "Sathi AI Smart Control" চালু করুন',
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'নোট: YouTube-এ নির্দিষ্ট ভিডিও প্লে করতে এই পারমিশন ছাড়াই কাজ করে; তবে ক্যামেরায় অটো ক্লিক ও ভিডিও ±১০s কাটার জন্য এটি অন রাখতে হবে।',
              style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.52)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Bangladesh Daily Briefing & Care Notifications
        _SectionCard(
          title: 'বাংলাদেশ ব্রিফিং ও নোটিফিকেশন',
          icon: Icons.notifications_active_outlined,
          accent: accent,
          children: [
            DropdownButtonFormField<String>(
              initialValue: c.settings.cityEn,
              dropdownColor: const Color(0xFF1A2440),
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('আপনার শহর (আবহাওয়া ও নামাজের সময়)'),
              items: BdCity.cities
                  .map((city) => DropdownMenuItem(
                        value: city.nameEn,
                        child: Text('${city.nameBn} (${city.nameEn})'),
                      ))
                  .toList(),
              onChanged: (v) async {
                if (v == null) return;
                await c.updateSettings(c.settings.copyWith(cityEn: v));
                await c.refreshBriefing();
              },
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('দৈনিক কেয়ার নোটিফিকেশন', style: TextStyle(color: Colors.white)),
              subtitle: const Text(
                'সকাল ৯টা ও রাত ১১:৩০-এ সাথী নিজে থেকেই খোঁজ নেবে',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              value: c.settings.careNotificationsEnabled,
              activeThumbColor: accent,
              onChanged: (v) async {
                await c.updateSettings(c.settings.copyWith(careNotificationsEnabled: v));
                await DeviceActionService.scheduleCareNotifications(
                  enable: v,
                  userName: c.settings.userName,
                );
              },
            ),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await c.sendTestCareNotification();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('টেস্ট নোটিফিকেশন পাঠানো হয়েছে!')),
                  );
                },
                icon: const Icon(Icons.notifications_outlined, size: 18),
                label: const Text('নোটিফিকেশন টেস্ট করুন'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Privacy PIN Lock & Offline Backup
        _SectionCard(
          title: 'প্রাইভেসি পিন ও অফলাইন ব্যাকআপ',
          icon: Icons.lock_outline_rounded,
          accent: accent,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('৪-সংখ্যার অ্যাপ পিন লক', style: TextStyle(color: Colors.white)),
              subtitle: Text(
                c.settings.pinLockEnabled
                    ? 'সুরক্ষিত — অ্যাপ খোলার সময় পিন চাইবে'
                    : 'চালু করে প্রাইভেট মেমোরি ও চ্যাট লক করুন',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              value: c.settings.pinLockEnabled,
              activeThumbColor: accent,
              onChanged: (enable) async {
                if (!enable) {
                  await c.configurePin(enabled: false);
                  return;
                }
                _showSetPinDialog(context, c);
              },
            ),
            if (c.settings.pinLockEnabled)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _showSetPinDialog(context, c),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('পিন পরিবর্তন করুন'),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      final data = c.exportBackupJson();
                      Clipboard.setData(ClipboardData(text: data));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('পুরো ব্যাকআপ JSON কপি করা হয়েছে!')),
                      );
                    },
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('JSON কপি'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _showImportBackupDialog(context, c),
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('রিস্টোর'),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Optional Cloud Backup (Supabase)
        _SectionCard(
          title: 'ক্লাউড ব্যাকআপ (অপশনাল Supabase)',
          icon: Icons.cloud_sync_rounded,
          accent: accent,
          children: [
            Text(
              'ডিফল্টভাবে সব ডাটা ফোনে লোকালি সেভ থাকে। চাইলে ফ্রি Supabase প্রজেক্টে মেমোরি ও কাজ ব্যাকআপ রাখতে পারবেন।',
              style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.62)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _sbUrlCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('Supabase Project URL (https://xxx.supabase.co)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _sbKeyCtrl,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDeco('Supabase Anon Key'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: c.isSyncing
                        ? null
                        : () async {
                            await _saveAll();
                            final res = await c.pushToCloud();
                            if (!mounted) return;
                            setState(() => _syncMessage = res.messageBn);
                          },
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: const Text('ব্যাকআপ'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: c.isSyncing
                        ? null
                        : () async {
                            await _saveAll();
                            final res = await c.pullFromCloud();
                            if (!mounted) return;
                            setState(() => _syncMessage = res.messageBn);
                          },
                    icon: const Icon(Icons.cloud_download_outlined, size: 18),
                    label: const Text('রিস্টোর'),
                  ),
                ),
              ],
            ),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(const ClipboardData(text: CloudSyncService.setupSql));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Supabase SQL কপি করা হয়েছে!')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: const Text('টেবিল বানানোর SQL কপি করুন'),
            ),
            if (_syncMessage != null)
              Text(
                _syncMessage!,
                style: TextStyle(fontSize: 12, color: accent),
              ),
          ],
        ),
      ],
    );
  }

  void _showSetPinDialog(BuildContext context, AssistantController c) {
    final pinCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF11182C),
        title: const Text('৪-সংখ্যার পিন সেট করুন', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          autofocus: true,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: 10),
          decoration: _inputDeco('যেমন: 1234').copyWith(counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () async {
              final pin = pinCtrl.text.trim();
              if (pin.length != 4) return;
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(ctx);
              await c.configurePin(enabled: true, newPin: pin);
              if (!mounted) return;
              messenger.showSnackBar(
                const SnackBar(content: Text('অ্যাপ পিন লক চালু হয়েছে!')),
              );
            },
            child: const Text('সেভ করুন'),
          ),
        ],
      ),
    );
  }

  void _showImportBackupDialog(BuildContext context, AssistantController c) {
    final jsonCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF11182C),
        title: const Text('ব্যাকআপ JSON রিস্টোর', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: jsonCtrl,
          maxLines: 5,
          style: const TextStyle(color: Colors.white, fontSize: 12),
          decoration: _inputDeco('কপি করা ব্যাকআপ JSON এখানে পেস্ট করুন...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final raw = jsonCtrl.text;
              Navigator.pop(ctx);
              final msg = await c.importBackupJson(raw);
              if (!mounted) return;
              messenger.showSnackBar(SnackBar(content: Text(msg)));
            },
            child: const Text('রিস্টোর'),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF1A2440),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.accent,
    required this.children,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF121A30),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 19),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}
