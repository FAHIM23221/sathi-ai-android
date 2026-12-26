import 'package:battery_plus/battery_plus.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';

class AwarenessService {
  final Battery _battery = Battery();

  Future<DeviceAwarenessSnapshot> capture() async {
    final now = DateTime.now();
    int level = -1;
    bool charging = false;
    try {
      level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      charging = state == BatteryState.charging || state == BatteryState.full;
    } catch (_) {
      level = -1;
    }

    final hour = now.hour;
    final periodBn = switch (hour) {
      >= 0 && < 5 => 'গভীর রাত',
      >= 5 && < 7 => 'ভোর',
      >= 7 && < 12 => 'সকাল',
      >= 12 && < 15 => 'দুপুর',
      >= 15 && < 18 => 'বিকেল',
      >= 18 && < 20 => 'সন্ধ্যা',
      _ => 'রাত',
    };

    final timeLabel = DateFormat('h:mm a').format(now);
    return DeviceAwarenessSnapshot(
      batteryLevel: level,
      isCharging: charging,
      timeLabelBn: timeLabel,
      periodBn: periodBn,
      now: now,
    );
  }

  String? buildProactiveMessage(
    DeviceAwarenessSnapshot snap,
    String userName,
    int pendingTasks,
  ) {
    if (snap.isLowBattery) {
      return '$userName, ফোনের ব্যাটারি মাত্র ${snap.batteryLevel}%! চার্জ না দিলে আমি বন্ধ হয়ে যাব কিন্তু—প্লিজ চার্জার লাগাও এখনই!';
    }
    if (snap.isLateNight) {
      return 'এখন ${snap.periodBn} (${snap.timeLabelBn}), $userName। এখনো জেগে আছো কেন? একটু রেস্ট নাও, বাকি কাজ কাল করব।';
    }
    if (pendingTasks > 0 && snap.now.hour >= 9 && snap.now.hour < 12) {
      return 'সুপ্রভাত $userName! আজকের জন্য $pendingTasks টা কাজ পেন্ডিং আছে। চা খেয়ে শুরু করব?';
    }
    return null;
  }
}
