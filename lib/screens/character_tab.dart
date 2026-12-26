import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/assistant_controller.dart';
import '../widgets/sathi_orb.dart';

class CharacterTab extends StatelessWidget {
  const CharacterTab({super.key, required this.controller, required this.onSelected});
  final AssistantController controller;
  final VoidCallback onSelected;

  void _showCreateCharacterDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    final styleCtrl = TextEditingController();
    final greetCtrl = TextEditingController();
    double pitch = 1.05;
    double rate = 0.48;
    int selectedHex = 0xFFF472B6;
    String selectedVoice = 'Aoede';
    const palette = [0xFF22D3EE, 0xFF8B5CF6, 0xFFF472B6, 0xFF34D399, 0xFFF59E0B, 0xFF60A5FA];

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF11182C),
          title: const Text('কাস্টম ক্যারেক্টার তৈরি', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _fieldDeco('নাম (যেমন: রিয়া / Nova)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: subCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _fieldDeco('ছোট পরিচয় (যেমন: পড়াশোনার কোচ)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: styleCtrl,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: _fieldDeco('ব্যক্তিত্ব / কীভাবে কথা বলবে...'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: greetCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _fieldDeco('প্রথম সালাম/গ্রিটিং (বাংলায়)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedVoice,
                  isExpanded: true,
                  dropdownColor: const Color(0xFF1A2440),
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: _fieldDeco('AI ভয়েস'),
                  items: GeminiVoiceOption.presets
                      .map((v) => DropdownMenuItem(
                            value: v.name,
                            child: Text(v.labelBn, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setStateDialog(() => selectedVoice = v);
                  },
                ),
                const SizedBox(height: 12),
                const Text('থিম কালার', style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: palette
                      .map((hex) => GestureDetector(
                            onTap: () => setStateDialog(() => selectedHex = hex),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selectedHex == hex ? Colors.white : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                Text('ফলব্যাক পিচ: ${pitch.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Slider(
                  value: pitch,
                  min: 0.7,
                  max: 1.4,
                  onChanged: (v) => setStateDialog(() => pitch = v),
                ),
                Text('ফলব্যাক স্পিড: ${rate.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Slider(
                  value: rate,
                  min: 0.35,
                  max: 0.7,
                  onChanged: (v) => setStateDialog(() => rate = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final persona = CharacterPersona(
                  id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  subtitle: subCtrl.text.trim().isEmpty ? 'কাস্টম AI ক্যারেক্টার' : subCtrl.text.trim(),
                  role: 'Custom Persona',
                  accentHex: selectedHex,
                  voicePitch: pitch,
                  voiceRate: rate,
                  geminiVoiceName: selectedVoice,
                  geminiVoiceStyle: styleCtrl.text.trim().isEmpty
                      ? 'Natural, warm, expressive companion speaking Bengali mixed with light English'
                      : styleCtrl.text.trim(),
                  systemStyle: styleCtrl.text.trim().isEmpty
                      ? 'You are $name, a caring helpful AI assistant speaking natural Bengali mixed with English.'
                      : styleCtrl.text.trim(),
                  greetingBn: greetCtrl.text.trim().isEmpty
                      ? 'হাই! আমি $name। কীভাবে সাহায্য করতে পারি?'
                      : greetCtrl.text.trim(),
                  isCustom: true,
                );
                controller.addCustomCharacter(persona);
                Navigator.pop(ctx);
                onSelected();
              },
              child: const Text('তৈরি করুন'),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDeco(String hint) => InputDecoration(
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

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final active = c.activeCharacter;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateCharacterDialog(context),
        backgroundColor: active.accentColor,
        foregroundColor: const Color(0xFF06101F),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('নতুন ক্যারেক্টার', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          const Text(
            'ক্যারেক্টার ও পার্সোনালিটি',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'যখন ইচ্ছা কম্প্যানিয়ন বা জারভিস মোডে সুইচ করুন',
            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 16),
          ...c.allCharacters.map((persona) {
            final isSelected = persona.id == active.id;
            return GestureDetector(
              onTap: () {
                c.selectCharacter(persona.id);
                onSelected();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSelected
                      ? persona.accentColor.withValues(alpha: 0.14)
                      : const Color(0xFF121A30),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? persona.accentColor
                        : Colors.white.withValues(alpha: 0.08),
                    width: isSelected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    SathiOrb(
                      mood: isSelected ? AssistantMood.happy : AssistantMood.calm,
                      accentColor: persona.accentColor,
                      soundLevel: isSelected ? 0.3 : 0.0,
                      isActive: isSelected,
                      size: 74,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  persona.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: persona.accentColor,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'অ্যাক্টিভ',
                                    style: TextStyle(
                                      color: Color(0xFF06101F),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              if (persona.isCustom)
                                IconButton(
                                  onPressed: () => c.deleteCustomCharacter(persona.id),
                                  icon: const Icon(Icons.delete_outline, color: Colors.white54, size: 18),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            persona.subtitle,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12.5),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '"${persona.greetingBn}"',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.52),
                              fontSize: 11.5,
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
