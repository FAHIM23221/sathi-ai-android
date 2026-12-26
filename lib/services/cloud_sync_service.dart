import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class CloudSyncResult {
  const CloudSyncResult({required this.ok, required this.messageBn});
  final bool ok;
  final String messageBn;
}

class CloudSyncService {
  static const String setupSql = '''
create table if not exists public.sathi_sync (
  user_id text primary key,
  memories jsonb default '[]'::jsonb,
  tasks jsonb default '[]'::jsonb,
  updated_at timestamptz default now()
);
alter table public.sathi_sync enable row level security;
create policy "Allow anon personal sync" on public.sathi_sync
  for all using (true) with check (true);
''';

  Uri _endpoint(String baseUrl, String query) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$normalized/rest/v1/sathi_sync$query');
  }

  Map<String, String> _headers(String anonKey) => {
        'apikey': anonKey.trim(),
        'Authorization': 'Bearer ${anonKey.trim()}',
        'Content-Type': 'application/json',
        'Prefer': 'resolution=merge-duplicates,return=minimal',
      };

  Future<CloudSyncResult> push({
    required AppSettings settings,
    required List<MemoryItem> memories,
    required List<TaskItem> tasks,
  }) async {
    if (!settings.hasSupabaseConfig) {
      return const CloudSyncResult(
        ok: false,
        messageBn: 'আগে Supabase URL এবং Anon Key দিন।',
      );
    }

    try {
      final userId = settings.userName.trim().toLowerCase().isEmpty
          ? 'default-user'
          : settings.userName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

      final resp = await http
          .post(
            _endpoint(settings.supabaseUrl, '?on_conflict=user_id'),
            headers: _headers(settings.supabaseAnonKey),
            body: jsonEncode({
              'user_id': userId,
              'memories': memories.map((m) => m.toJson()).toList(),
              'tasks': tasks.map((t) => t.toJson()).toList(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return const CloudSyncResult(
          ok: true,
          messageBn: 'Supabase-এ মেমোরি ও কাজ সেভ হয়েছে!',
        );
      }
      return CloudSyncResult(
        ok: false,
        messageBn: 'সিঙ্ক ব্যর্থ (HTTP ${resp.statusCode}): টেবিল তৈরি আছে কি না দেখুন।',
      );
    } catch (e) {
      return CloudSyncResult(
        ok: false,
        messageBn: 'নেটওয়ার্ক ত্রুটি: $e',
      );
    }
  }

  Future<(CloudSyncResult, List<MemoryItem>?, List<TaskItem>?)> pull({
    required AppSettings settings,
  }) async {
    if (!settings.hasSupabaseConfig) {
      return (
        const CloudSyncResult(
          ok: false,
          messageBn: 'আগে Supabase URL এবং Anon Key দিন।',
        ),
        null,
        null,
      );
    }
    try {
      final userId = settings.userName.trim().toLowerCase().isEmpty
          ? 'default-user'
          : settings.userName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

      final resp = await http
          .get(
            _endpoint(settings.supabaseUrl, '?user_id=eq.${Uri.encodeComponent(userId)}&select=memories,tasks'),
            headers: _headers(settings.supabaseAnonKey),
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final rows = jsonDecode(resp.body) as List<dynamic>;
        if (rows.isEmpty) {
          return (
            const CloudSyncResult(ok: true, messageBn: 'ক্লাউডে এখনো কোনো ব্যাকআপ নেই।'),
            null,
            null,
          );
        }
        final row = rows.first as Map<String, dynamic>;
        final memories = (row['memories'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(MemoryItem.fromJson)
            .toList();
        final tasks = (row['tasks'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(TaskItem.fromJson)
            .toList();
        return (
          const CloudSyncResult(ok: true, messageBn: 'ক্লাউড থেকে ডাটা রিস্টোর হয়েছে!'),
          memories,
          tasks,
        );
      }
      return (
        CloudSyncResult(ok: false, messageBn: 'রিস্টোর ব্যর্থ (HTTP ${resp.statusCode})'),
        null,
        null,
      );
    } catch (e) {
      return (CloudSyncResult(ok: false, messageBn: 'নেটওয়ার্ক ত্রুটি: $e'), null, null);
    }
  }
}
