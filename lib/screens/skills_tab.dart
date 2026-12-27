import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/assistant_controller.dart';
import '../services/briefing_service.dart';
import '../services/routine_service.dart';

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

  void _showAddExpenseDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'খাবার';
    bool isIncome = false;
    const categories = ['খাবার', 'যাতায়াত', 'কেনাকাটা', 'বিল', 'আয়', 'সাধারণ'];

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF11182C),
          title: const Text('নতুন আয় / খরচ লিখুন (৳)', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('খরচ (−)')),
                        selected: !isIncome,
                        selectedColor: const Color(0xFFF43F5E).withValues(alpha: 0.35),
                        onSelected: (_) => setDialogState(() {
                          isIncome = false;
                          if (category == 'আয়') category = 'খাবার';
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('আয় (+)')),
                        selected: isIncome,
                        selectedColor: const Color(0xFF10B981).withValues(alpha: 0.35),
                        onSelected: (_) => setDialogState(() {
                          isIncome = true;
                          category = 'আয়';
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'টাকার পরিমাণ (যেমন: 150)',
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
                  controller: titleCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'বিবরণ (যেমন: রিকশা / দুপুরের খাবার)',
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
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: const Color(0xFF1A2440),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFF1A2440),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: categories
                      .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
            FilledButton(
              onPressed: () {
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (amount <= 0) return;
                controller.addExpense(
                  title: titleCtrl.text,
                  amount: amount,
                  category: category,
                  isIncome: isIncome,
                );
                Navigator.pop(ctx);
              },
              child: const Text('সেভ করুন'),
            ),
          ],
        ),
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
            'স্কিলস ও রুটিন',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'দৈনিক ব্রিফিং, স্মার্ট রুটিন, কুইক টুলস ও টু-ডু লিস্ট',
            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 14),

          // Live Bangladesh Weather + Prayer Times Briefing Card
          _DailyBriefingCard(
            briefing: c.briefing,
            loading: c.loadingBriefing,
            cityNameEn: c.settings.cityEn,
            accent: accent,
            onRefresh: c.refreshBriefing,
            onSpeakBriefing: () {
              c.runRoutine(RoutineId.goodMorning);
              onOpenChat();
            },
          ),
          const SizedBox(height: 18),

          // Smart Multi-Action Routines
          const Text(
            'স্মার্ট রুটিন (১ ট্যাপে একাধিক কাজ)',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: SmartRoutine.all.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, idx) {
                final r = SmartRoutine.all[idx];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    c.runRoutine(r.id);
                    onOpenChat();
                  },
                  child: Container(
                    width: 152,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D36),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${r.emoji} ${r.titleBn}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          r.subtitleBn,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 11,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),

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

          // Expense & Income Tracker (BDT ৳)
          _ExpenseTrackerCard(
            controller: c,
            accent: accent,
            onAdd: () => _showAddExpenseDialog(context),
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

class _DailyBriefingCard extends StatelessWidget {
  const _DailyBriefingCard({
    required this.briefing,
    required this.loading,
    required this.cityNameEn,
    required this.accent,
    required this.onRefresh,
    required this.onSpeakBriefing,
  });

  final DailyBriefingData? briefing;
  final bool loading;
  final String cityNameEn;
  final Color accent;
  final VoidCallback onRefresh;
  final VoidCallback onSpeakBriefing;

  @override
  Widget build(BuildContext context) {
    final city = BdCity.byName(cityNameEn);
    final w = briefing?.weather;
    final p = briefing?.prayerTimes;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.16),
            const Color(0xFF121A30),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('☀️', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${city.nameBn} • আজকের ব্রিফিং',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                onPressed: loading ? null : onRefresh,
                icon: loading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                      )
                    : Icon(Icons.refresh_rounded, color: accent, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (w != null)
            Text(
              '🌡️ ${w.tempC.round()}°C • ${w.conditionBn} (বৃষ্টির সম্ভাবনা ${w.rainChance}%)',
              style: const TextStyle(color: Colors.white, fontSize: 13),
            )
          else
            Text(
              loading ? 'আবহাওয়া ও নামাজের সময় আনা হচ্ছে...' : 'লাইভ আবহাওয়া দেখতে রিফ্রেশ চাপুন',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12.5),
            ),
          if (p != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _PrayerPill('ফজর', p.fajr),
                _PrayerPill('যোহর', p.dhuhr),
                _PrayerPill('আসর', p.asr),
                _PrayerPill('মাগরিব', p.maghrib),
                _PrayerPill('এশা', p.isha),
              ],
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onSpeakBriefing,
              icon: const Icon(Icons.volume_up_rounded, size: 18),
              label: const Text('ভয়েসে ব্রিফিং শোনাও'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerPill extends StatelessWidget {
  const _PrayerPill(this.label, this.time);
  final String label;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label $time',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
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

class _ExpenseTrackerCard extends StatelessWidget {
  const _ExpenseTrackerCard({
    required this.controller,
    required this.accent,
    required this.onAdd,
  });

  final AssistantController controller;
  final Color accent;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final recent = c.expenses.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF121A30),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('৳', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF34D399))),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'হিসাব ও খরচ ট্র্যাকার',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15.5),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onAdd,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('যোগ', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MoneyStatChip(
                  label: 'আজকের খরচ',
                  amount: c.todayExpenseTotal,
                  color: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MoneyStatChip(
                  label: 'এই মাসের খরচ',
                  amount: c.monthExpenseTotal,
                  color: const Color(0xFFF43F5E),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MoneyStatChip(
                  label: 'এই মাসের আয়',
                  amount: c.monthIncomeTotal,
                  color: const Color(0xFF34D399),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            Text(
              'ভয়েস বা চ্যাটে বলো: "আজকে ১৫০ টাকা রিকশা" অথবা উপরের + যোগ বাটনে চাপো।',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12.5),
            )
          else
            ...recent.map((e) {
              final amtColor = e.isIncome ? const Color(0xFF34D399) : const Color(0xFFFDA4AF);
              final prefix = e.isIncome ? '+' : '−';
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.title,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              e.category,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$prefix৳${e.amount.toStringAsFixed(0)}',
                        style: TextStyle(color: amtColor, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.only(left: 8),
                        onPressed: () => c.deleteExpense(e.id),
                        icon: const Icon(Icons.delete_outline, color: Colors.white38, size: 18),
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

class _MoneyStatChip extends StatelessWidget {
  const _MoneyStatChip({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 10.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '৳${amount.toStringAsFixed(0)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
