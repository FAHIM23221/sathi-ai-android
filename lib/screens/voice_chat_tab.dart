import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/assistant_controller.dart';
import '../widgets/sathi_orb.dart';

class VoiceChatTab extends StatefulWidget {
  const VoiceChatTab({super.key, required this.controller});
  final AssistantController controller;

  @override
  State<VoiceChatTab> createState() => _VoiceChatTabState();
}

class _VoiceChatTabState extends State<VoiceChatTab> {
  final TextEditingController _input = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _searching = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _input.dispose();
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text;
    _input.clear();
    await widget.controller.sendMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final accent = c.activeCharacter.accentColor;
    final moodColor = c.mood.colorForAccent(accent);
    final isOrbActive = c.isSpeaking ||
        c.isThinking ||
        (c.isListening && (c.liveTranscript.isNotEmpty || c.soundLevel > 0.24));
    final displayedMessages = _searchQuery.trim().isEmpty
        ? c.messages
        : c.messages
            .where((m) => m.text.toLowerCase().contains(_searchQuery.trim().toLowerCase()))
            .toList();

    return Column(
      children: [
        // Top header with character badge + awareness pill + search toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: moodColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: moodColor.withValues(alpha: 0.7),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            c.activeCharacter.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${c.mood.labelBn} • ${c.hasGeminiKey && c.settings.useGeminiNeuralVoice ? "AI Voice (${c.activeVoiceName})" : (c.hasGeminiKey ? "Gemini Live" : "Demo • System TTS")}${c.isAlwaysOnLiveActive ? " • LIVE" : (c.hasGeminiKey && c.settings.useNativeAudioMic ? " • AI Mic" : "")}',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.isAlwaysOnLiveActive
                            ? const Color(0xFF34D399)
                            : Colors.white.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              _AwarenessChip(
                awareness: c.awareness,
                accent: accent,
                onTap: () => c.triggerProactiveCheckIn(),
              ),
              IconButton(
                tooltip: 'চ্যাট সার্চ',
                onPressed: () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) {
                      _searchCtrl.clear();
                      _searchQuery = '';
                    }
                  });
                },
                icon: Icon(
                  _searching ? Icons.search_off_rounded : Icons.search_rounded,
                  color: _searching ? accent : Colors.white.withValues(alpha: 0.7),
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'চ্যাট ক্লিয়ার',
                onPressed: () => c.clearChat(),
                icon: Icon(
                  Icons.refresh_rounded,
                  color: Colors.white.withValues(alpha: 0.7),
                  size: 20,
                ),
              ),
            ],
          ),
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'পুরোনো চ্যাট খুঁজুন...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.42)),
                prefixIcon: Icon(Icons.search_rounded, color: accent, size: 19),
                filled: true,
                fillColor: const Color(0xFF151E35),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

        // Compact animated orb hero
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SathiOrb(
                mood: c.mood,
                accentColor: accent,
                soundLevel: c.soundLevel,
                isActive: isOrbActive,
                size: 162,
                onTap: () {
                  if (c.isSpeaking) {
                    c.stopSpeaking();
                  } else {
                    c.toggleListening();
                  }
                },
              ),
              if (c.liveTranscript.isNotEmpty)
                GestureDetector(
                  onTap: c.isRecordingNativeAudio
                      ? c.toggleListening
                      : c.submitPendingTranscriptNow,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: (c.isRecordingNativeAudio ? const Color(0xFFEF4444) : moodColor)
                          .withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (c.isRecordingNativeAudio ? const Color(0xFFFCA5A5) : moodColor)
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            c.isRecordingNativeAudio
                                ? '🔴 ${c.liveTranscript}'
                                : '🎙️ ${c.liveTranscript}',
                            style: const TextStyle(fontSize: 13, color: Colors.white),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          c.isRecordingNativeAudio ? Icons.stop_circle_rounded : Icons.send_rounded,
                          size: 16,
                          color: c.isRecordingNativeAudio ? const Color(0xFFFCA5A5) : moodColor,
                        ),
                      ],
                    ),
                  ),
                ),
              if (c.statusBanner != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF172038),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.statusBanner!,
                            style: const TextStyle(fontSize: 12, color: Colors.white70),
                          ),
                        ),
                        GestureDetector(
                          onTap: c.clearStatusBanner,
                          child: const Icon(Icons.close, size: 16, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Quick action chips
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              _QuickChip(
                label: 'আজকে কেমন আছি?',
                onTap: () => c.sendMessage('আজকে একটু ক্লান্ত লাগছে, আমার খোঁজ নাও'),
              ),
              _QuickChip(
                label: '🔋 ব্যাটারি চেক',
                onTap: () => c.sendMessage('ফোনের ব্যাটারি কত আছে?'),
              ),
              _QuickChip(
                label: '📝 কাজ যোগ',
                onTap: () {
                  _input.text = 'রিমাইন্ডার দাও: ';
                  _input.selection = TextSelection.fromPosition(
                    TextPosition(offset: _input.text.length),
                  );
                },
              ),
              _QuickChip(
                label: '🧠 কী মনে আছে?',
                onTap: () => c.sendMessage('আমার সম্পর্কে কী কী মনে আছে তোমার?'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Chat stream
        Expanded(
          child: displayedMessages.isEmpty
              ? Center(
                  child: Text(
                    'কোনো মেসেজ খুঁজে পাওয়া যায়নি',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13.5),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                  itemCount: displayedMessages.length,
                  itemBuilder: (context, index) {
                    final msg = displayedMessages[index];
                    return _ChatBubble(message: msg, accent: accent);
                  },
                ),
        ),

        // Pending image attachment preview
        if (c.pendingImageBase64 != null)
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF131B30),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    base64Decode(c.pendingImageBase64!),
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'ছবি সংযুক্ত করা হয়েছে—প্রশ্ন লিখে পাঠান',
                    style: TextStyle(fontSize: 12.5, color: Colors.white70),
                  ),
                ),
                IconButton(
                  onPressed: c.clearPendingImage,
                  icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                ),
              ],
            ),
          ),

        // Bottom composer bar
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1222),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'ক্যামেরা / গ্যালারি',
                onPressed: () => _showImagePickerSheet(context, c),
                icon: Icon(Icons.camera_alt_outlined, color: accent),
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  style: const TextStyle(color: Colors.white, fontSize: 14.5),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'বাংলা বা English-এ লেখো...',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.42)),
                    filled: true,
                    fillColor: const Color(0xFF151E35),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Mic button — clean Tap-to-Talk (default) or steady Always-On LIVE
              GestureDetector(
                onTap: c.toggleListening,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.isAlwaysOnLiveActive
                        ? const Color(0xFF10B981).withValues(alpha: 0.22)
                        : (c.isListening
                            ? const Color(0xFFEF4444)
                            : accent.withValues(alpha: 0.18)),
                    border: Border.all(
                      color: c.isAlwaysOnLiveActive
                          ? const Color(0xFF34D399)
                          : (c.isListening ? const Color(0xFFFCA5A5) : accent),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    c.isAlwaysOnLiveActive
                        ? Icons.mic_rounded
                        : (c.isListening ? Icons.stop_rounded : Icons.mic_rounded),
                    color: c.isAlwaysOnLiveActive
                        ? const Color(0xFF34D399)
                        : Colors.white,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Send button
              GestureDetector(
                onTap: _send,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [accent, const Color(0xFF6366F1)],
                    ),
                  ),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showImagePickerSheet(BuildContext context, AssistantController c) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF11182C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ভিশন (ছবি দেখান)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded, color: Color(0xFF22D3EE)),
                title: const Text('ক্যামেরা দিয়ে ছবি তুলুন', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  c.pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Color(0xFFA78BFA)),
                title: const Text('গ্যালারি থেকে ছবি বাছাই করুন', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  c.pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AwarenessChip extends StatelessWidget {
  const _AwarenessChip({
    required this.awareness,
    required this.accent,
    required this.onTap,
  });

  final DeviceAwarenessSnapshot awareness;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final batText = awareness.batteryLevel >= 0 ? '${awareness.batteryLevel}%' : '--%';
    final batColor = awareness.isLowBattery ? const Color(0xFFF59E0B) : accent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF131C33),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: batColor.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              awareness.isCharging ? Icons.battery_charging_full : Icons.battery_std,
              size: 15,
              color: batColor,
            ),
            const SizedBox(width: 4),
            Text(
              '$batText • ${awareness.periodBn}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white)),
        backgroundColor: const Color(0xFF141E36),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onPressed: onTap,
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.accent});
  final ChatMessage message;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final timeStr = DateFormat('h:mm a').format(message.timestamp);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: isUser
              ? LinearGradient(colors: [accent.withValues(alpha: 0.82), const Color(0xFF4F46E5)])
              : null,
          color: isUser ? null : const Color(0xFF131C33),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser ? null : Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.imageBase64 != null && message.imageBase64!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    base64Decode(message.imageBase64!),
                    height: 140,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            Text(
              message.text,
              style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.4),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.58)),
                ),
                if (message.skillTag != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      message.skillTag!,
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
