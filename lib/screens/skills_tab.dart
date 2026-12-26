import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/assistant_controller.dart';

class SkillsTab extends StatelessWidget {
  const SkillsTab({super.key, required this.controller, required this.onOpenChat});
  final AssistantController controller;
  final VoidCallback onOpenChat;

  void _showAddTaskDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final dueCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF11182C),
        title: const Text('নতুন কাজ / রিমাইন্ডার', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'কী করতে হবে?',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF1A2440),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dueCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'কখন? (যেমন: রাত ৯টা / কাল সকাল)',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF1A2440),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              controller.addTask(titleCtrl.text, dueLabel: dueCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
  }

  void _showPromptLauncher(
    BuildContext context, {
    required String title,
    required String hint,
    required void Function(String value) onSubmit,
  }) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF11182C),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          autofocus: true,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: const Color(0xFF1A2440),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final val = ctrl.text.trim();
              Navigator.pop(ctx);
              if (val.isNotEmpty) onSubmit(val);
            },
            child: const Text('চালান'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final accent = c.activeCharacter.accentColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddTaskDialog(context),
        backgroundColor: accent,
        foregroundColor: const Color(0xFF06101F),
        icon: const Icon(Icons.add_task_rounded),
        label: const Text('নতুন কাজ', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          const Text(
            'স্কিলস ও অ্যাকশন',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'অ্যাসিস্ট্যান্টের কুইক টুলস এবং টু-ডু লিস্ট',
            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 16),

          // Quick Skills Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _SkillCard(
                icon: Icons.camera_alt_rounded,
                title: 'ক্যামেরা ভিশন',
                subtitle: 'ছবি দেখে উত্তর',
                color: const Color(0xFF22D3EE),
                onTap: () async {
                  await c.pickImage(ImageSource.camera);
                  onOpenChat();
                },
              ),
              _SkillCard(
                icon: Icons.travel_explore_rounded,
                title: 'Google সার্চ',
                subtitle: 'ওয়েবে দ্রুত খোঁজ',
                color: const Color(0xFF60A5FA),
                onTap: () => _showPromptLauncher(
                  context,
                  title: 'Google সার্চ',
                  hint: 'কী খুঁজতে চান?',
                  onSubmit: c.openWebSearch,
                ),
              ),
              _SkillCard(
                icon: Icons.play_circle_outline_rounded,
                title: 'YouTube সার্চ',
                subtitle: 'ভিডিও খুঁজে দিন',
                color: const Color(0xFFF43F5E),
                onTap: () => _showPromptLauncher(
                  context,
                  title: 'YouTube সার্চ',
                  hint: 'কোন ভিডিও খুঁজবেন?',
                  onSubmit: c.openYouTubeSearch,
                ),
              ),
              _SkillCard(
                icon: Icons.battery_saver_rounded,
                title: 'ব্যাটারি ও সময়',
                subtitle: c.awareness.batteryLevel >= 0
                    ? '${c.awareness.batteryLevel}% • ${c.awareness.periodBn}'
                    : 'চেক-ইন করুন',
                color: const Color(0xFF34D399),
                onTap: () {
                  c.triggerProactiveCheckIn();
                  onOpenChat();
                },
              ),
              _SkillCard(
                icon: Icons.map_outlined,
                title: 'ম্যাপ ও লোকেশন',
                subtitle: 'আশেপাশে খুঁজুন',
                color: const Color(0xFFF59E0B),
                onTap: () => _showPromptLauncher(
                  context,
                  title: 'Maps সার্চ',
                  hint: 'যেমন: nearby hospital / cafe',
                  onSubmit: c.openMaps,
                ),
              ),
              _SkillCard(
                icon: Icons.call_outlined,
                title: 'কুইক ডায়াল',
                subtitle: 'কল করুন',
                color: const Color(0xFFA78BFA),
                onTap: () => _showPromptLauncher(
                  context,
                  title: 'ফোন নম্বর লিখুন',
                  hint: '01XXXXXXXXX',
                  onSubmit: c.openDialer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // To-Do section
          Row(
            children: [
              const Text(
                'টু-ডু ও রিমাইন্ডার',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${c.pendingTaskCount} পেন্ডিং',
                  style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (c.tasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF121A30),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Text(
                'কোনো কাজ যোগ করা নেই। চ্যাটে বলুন "রিমাইন্ডার দাও..." অথবা নিচের + বাটনে চাপুন।',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 13.5),
              ),
            )
          else
            ...c.tasks.map(
              (task) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF121A30),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: CheckboxListTile(
                  value: task.isDone,
                  activeColor: accent,
                  checkColor: const Color(0xFF06101F),
                  title: Text(
                    task.title,
                    style: TextStyle(
                      color: task.isDone ? Colors.white38 : Colors.white,
                      decoration: task.isDone ? TextDecoration.lineThrough : null,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: task.dueLabel != null
                      ? Text(task.dueLabel!, style: TextStyle(color: accent.withValues(alpha: 0.8), fontSize: 12))
                      : null,
                  secondary: IconButton(
                    onPressed: () => c.deleteTask(task.id),
                    icon: const Icon(Icons.delete_outline, color: Colors.white54, size: 20),
                  ),
                  onChanged: (_) => c.toggleTask(task.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF121A30),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.58), fontSize: 11.5),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
