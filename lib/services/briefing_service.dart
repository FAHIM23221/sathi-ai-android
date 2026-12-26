import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class BdCity {
  const BdCity({
    required this.nameBn,
    required this.nameEn,
    required this.lat,
    required this.lon,
  });

  final String nameBn;
  final String nameEn;
  final double lat;
  final double lon;

  static const List<BdCity> cities = [
    BdCity(nameBn: 'ঢাকা', nameEn: 'Dhaka', lat: 23.8103, lon: 90.4125),
    BdCity(nameBn: 'চট্টগ্রাম', nameEn: 'Chattogram', lat: 22.3569, lon: 91.7832),
    BdCity(nameBn: 'সিলেট', nameEn: 'Sylhet', lat: 24.8949, lon: 91.8687),
    BdCity(nameBn: 'রাজশাহী', nameEn: 'Rajshahi', lat: 24.3745, lon: 88.6042),
    BdCity(nameBn: 'খুলনা', nameEn: 'Khulna', lat: 22.8456, lon: 89.5403),
    BdCity(nameBn: 'বরিশাল', nameEn: 'Barishal', lat: 22.7010, lon: 90.3535),
    BdCity(nameBn: 'রংপুর', nameEn: 'Rangpur', lat: 25.7439, lon: 89.2752),
    BdCity(nameBn: 'ময়মনসিংহ', nameEn: 'Mymensingh', lat: 24.7471, lon: 90.4203),
  ];

  static BdCity byName(String nameEn) {
    return cities.firstWhere(
      (c) => c.nameEn.toLowerCase() == nameEn.trim().toLowerCase(),
      orElse: () => cities.first,
    );
  }
}

class WeatherSummary {
  const WeatherSummary({
    required this.cityBn,
    required this.tempC,
    required this.rainChance,
    required this.conditionBn,
  });

  final String cityBn;
  final double tempC;
  final int rainChance;
  final String conditionBn;
}

class PrayerTimesSummary {
  const PrayerTimesSummary({
    required this.fajr,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  final String fajr;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;
}

class DailyBriefingData {
  const DailyBriefingData({
    required this.city,
    this.weather,
    this.prayerTimes,
    required this.fetchedAt,
  });

  final BdCity city;
  final WeatherSummary? weather;
  final PrayerTimesSummary? prayerTimes;
  final DateTime fetchedAt;

  String toSpokenSummaryBn(String userName, int pendingTasks) {
    final buf = StringBuffer();
    buf.write('আসসালামু আলাইকুম $userName! ');
    if (weather != null) {
      final t = weather!.tempC.round();
      buf.write('${weather!.cityBn}র আবহাওয়া এখন $t ডিগ্রি, ${weather!.conditionBn}');
      if (weather!.rainChance >= 30) {
        buf.write('—বৃষ্টির সম্ভাবনা ${weather!.rainChance}%');
      }
      buf.write('। ');
    }
    if (prayerTimes != null) {
      buf.write('আজ ফজর ${prayerTimes!.fajr}, মাগরিব ${prayerTimes!.maghrib}, এশা ${prayerTimes!.isha}। ');
    }
    if (pendingTasks > 0) {
      buf.write('আর তোমার $pendingTasks টা কাজ পেন্ডিং আছে।');
    } else {
      buf.write('আজকের জন্য কোনো কাজ পেন্ডিং নেই—দারুণ দিন হোক!');
    }
    return buf.toString();
  }
}

class BriefingService {
  Future<DailyBriefingData> fetch(String cityNameEn) async {
    final city = BdCity.byName(cityNameEn);
    final results = await Future.wait<dynamic>([
      _fetchWeather(city),
      _fetchPrayerTimes(city),
    ]);
    return DailyBriefingData(
      city: city,
      weather: results[0] as WeatherSummary?,
      prayerTimes: results[1] as PrayerTimesSummary?,
      fetchedAt: DateTime.now(),
    );
  }

  Future<WeatherSummary?> _fetchWeather(BdCity city) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${city.lat}&longitude=${city.lon}'
        '&current=temperature_2m,weather_code'
        '&daily=precipitation_probability_max'
        '&timezone=Asia%2FDhaka&forecast_days=1',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>? ?? {};
      final daily = json['daily'] as Map<String, dynamic>? ?? {};
      final temp = (current['temperature_2m'] as num?)?.toDouble() ?? 0.0;
      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      final rainList = daily['precipitation_probability_max'] as List<dynamic>? ?? [];
      final rain = rainList.isNotEmpty ? ((rainList.first as num?)?.toInt() ?? 0) : 0;

      return WeatherSummary(
        cityBn: city.nameBn,
        tempC: temp,
        rainChance: rain,
        conditionBn: _wmoConditionBn(code),
      );
    } catch (_) {
      return null;
    }
  }

  Future<PrayerTimesSummary?> _fetchPrayerTimes(BdCity city) async {
    try {
      final now = DateTime.now();
      final dateStr = DateFormat('dd-MM-yyyy').format(now);
      final uri = Uri.parse(
        'https://api.aladhan.com/v1/timings/$dateStr'
        '?latitude=${city.lat}&longitude=${city.lon}&method=1',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final timings = (json['data']?['timings'] as Map<String, dynamic>?) ?? {};
      String cleanTime(String key) {
        final raw = (timings[key] as String? ?? '').split(' ').first.trim();
        if (raw.isEmpty) return '--:--';
        try {
          final parsed = DateFormat('HH:mm').parse(raw);
          return DateFormat('h:mm a').format(parsed);
        } catch (_) {
          return raw;
        }
      }

      return PrayerTimesSummary(
        fajr: cleanTime('Fajr'),
        dhuhr: cleanTime('Dhuhr'),
        asr: cleanTime('Asr'),
        maghrib: cleanTime('Maghrib'),
        isha: cleanTime('Isha'),
      );
    } catch (_) {
      return null;
    }
  }

  static String _wmoConditionBn(int code) {
    if (code == 0) return 'পরিষ্কার আকাশ';
    if (code == 1 || code == 2) return 'হালকা মেঘলা';
    if (code == 3) return 'মেঘলা';
    if (code == 45 || code == 48) return 'কুয়াশাচ্ছন্ন';
    if (code >= 51 && code <= 57) return 'গুঁড়ি গুঁড়ি বৃষ্টি';
    if (code >= 61 && code <= 67) return 'বৃষ্টি হচ্ছে';
    if (code >= 80 && code <= 82) return 'বৃষ্টির সম্ভাবনা';
    if (code >= 95) return 'বজ্রবৃষ্টি';
    return 'স্বাভাবিক আবহাওয়া';
  }
}
