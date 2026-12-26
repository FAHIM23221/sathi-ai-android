enum RoutineId {
  goodMorning,
  goodNight,
  studyFocus,
  emergencyTorch,
}

class SmartRoutine {
  const SmartRoutine({
    required this.id,
    required this.titleBn,
    required this.subtitleBn,
    required this.emoji,
  });

  final RoutineId id;
  final String titleBn;
  final String subtitleBn;
  final String emoji;

  static const List<SmartRoutine> all = [
    SmartRoutine(
      id: RoutineId.goodMorning,
      titleBn: 'গুড মর্নিং',
      subtitleBn: 'আবহাওয়া + নামাজ + আজকের কাজ',
      emoji: '☀️',
    ),
    SmartRoutine(
      id: RoutineId.goodNight,
      titleBn: 'গুড নাইট',
      subtitleBn: 'টর্চ বন্ধ + ৬:৩০ অ্যালার্ম',
      emoji: '🌙',
    ),
    SmartRoutine(
      id: RoutineId.studyFocus,
      titleBn: 'ফোকাস মোড',
      subtitleBn: '২৫ মিনিটের Pomodoro টাইমার',
      emoji: '📚',
    ),
    SmartRoutine(
      id: RoutineId.emergencyTorch,
      titleBn: 'ফ্ল্যাশ অ্যালার্ট',
      subtitleBn: 'টর্চ চালু + দ্রুত সহায়তা',
      emoji: '🔦',
    ),
  ];

  static RoutineId? detectFromText(String raw) {
    final q = raw.toLowerCase().trim();
    if (RegExp(r'(good\s*morning|গুড\s*মর্নিং|সুপ্রভাত|আজকের\s*ব্রিফিং|দৈনিক\s*ব্রিফিং)').hasMatch(q)) {
      return RoutineId.goodMorning;
    }
    if (RegExp(r'(good\s*night|গুড\s*নাইট|শুভ\s*রাত্রি|ঘুমাতে\s*যাচ্ছি)').hasMatch(q)) {
      return RoutineId.goodNight;
    }
    if (RegExp(r'(study\s*mode|focus\s*mode|pomodoro|পড়তে\s*বসছি|পড়তে\s*বসছি|ফোকাস\s*মোড)').hasMatch(q)) {
      return RoutineId.studyFocus;
    }
    if (RegExp(r'(emergency\s*torch|ফ্ল্যাশ\s*অ্যালার্ট)').hasMatch(q)) {
      return RoutineId.emergencyTorch;
    }
    return null;
  }
}
