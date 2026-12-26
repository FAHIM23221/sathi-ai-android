import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/assistant_controller.dart';

class MemoryTab extends StatefulWidget {
  const MemoryTab({super.key, required this.controller});
  final AssistantController controller;

  @override
  State<MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends State<MemoryTab> {
  MemoryCategory? _filter;

  void _showAddMemoryDialog(BuildContext context) {
    final textCtrl = TextEditingController();
    MemoryCategory selected = MemoryCategory.user;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF11182C),
          title: const Text('নতুন মেমোরি যোগ করুন', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textCtrl,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'যেমন: আমি রাত ১২টার পর ঘুমাই / আমার মায়ের নাম...',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                  filled: true,
                  fillColor: const Color(0xFF1A2440),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MemoryCategory>(
                initialValue: selected,
                dropdownColor: const Color(0xFF1A2440),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFF1A2440),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: MemoryCategory.values
                    .map((cat) => DropdownMenuItem(
                          value: cat,
                          child: Text(cat.labelBn),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setStateDialog(() => selected = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('বাতিল'),
            ),
            FilledButton(
              onPressed: () {
                widget.controller.addMemory(textCtrl.text, selected);
                Navigator.pop(ctx);
              },
              child: const Text('সেভ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final accent = c.activeCharacter.accentColor;
    final items = _filter == null
        ? c.memories
        : c.memories.where((m) => m.category == _filter).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddMemoryDialog(context),
        backgroundColor: accent,
        foregroundColor: const Color(0xFF06101F),
        icon: const Icon(Icons.add_rounded),
        label: const Text('যোগ করুন', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'পারসিস্টেন্ট মেমোরি',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  '${c.activeCharacter.name} তোমার সম্পর্কে যা মনে রেখেছে (${c.memories.length} টি)',
                  style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
                ),
                if (c.moodLogs.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _MoodJournalStrip(logs: c.moodLogs, accent: accent),
                ],
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _FilterPill(
                  label: 'সব',
                  selected: _filter == null,
                  accent: accent,
                  onTap: () => setState(() => _filter = null),
                ),
                ...MemoryCategory.values.map(
                  (cat) => _FilterPill(
                    label: cat.labelBn,
                    selected: _filter == cat,
                    accent: accent,
                    onTap: () => setState(() => _filter = cat),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.psychology_outlined, size: 54, color: accent.withValues(alpha: 0.55)),
                          const SizedBox(height: 12),
                          const Text(
                            'এখনো কোনো মেমোরি নেই',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'চ্যাটে নিজের নাম, অভ্যাস বা পছন্দের কথা বলো—আমি নিজেই এখানে সেভ করে রাখব!',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.58)),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: items.length,
                    itemBuilder: (context, idx) {
                      final m = items[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF121A30),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: m.pinned
                                ? accent.withValues(alpha: 0.65)
                                : Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    m.category.labelBn,
                                    style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(4),
                                  onPressed: () => c.togglePinMemory(m.id),
                                  icon: Icon(
                                    m.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                                    size: 18,
                                    color: m.pinned ? accent : Colors.white54,
                                  ),
                                ),
                                IconButton(
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(4),
                                  onPressed: () => c.deleteMemory(m.id),
                                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.white54),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              m.text,
                              style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.4),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              DateFormat('dd MMM yyyy • h:mm a').format(m.createdAt),
                              style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.45)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        backgroundColor: const Color(0xFF131C33),
        selectedColor: accent.withValues(alpha: 0.25),
        labelStyle: TextStyle(
          fontSize: 12.5,
          color: selected ? accent : Colors.white70,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        side: BorderSide(
          color: selected ? accent : Colors.white.withValues(alpha: 0.12),
        ),
      ),
    );
  }
}

class _MoodJournalStrip extends StatelessWidget {
  const _MoodJournalStrip({required this.logs, required this.accent});
  final List<MoodLogEntry> logs;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final counts = <AssistantMood, int>{};
    for (final entry in logs.take(40)) {
      counts[entry.mood] = (counts[entry.mood] ?? 0) + 1;
    }
    final topMoods = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF121A30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_graph_rounded, color: accent, size: 16),
              const SizedBox(width: 6),
              const Text(
                'মুড ডায়েরি (সাম্প্রতিক)',
                style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '${logs.length} লগ',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: topMoods.take(5).map((e) {
              final col = e.key.colorForAccent(accent);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: col.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: col.withValues(alpha: 0.45)),
                ),
                child: Text(
                  '${e.key.labelBn} · ${e.value}',
                  style: TextStyle(color: col, fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
