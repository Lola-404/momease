import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

enum PregnancyMood { good, neutral, low }

class PregnancyMoodService {
  PregnancyMoodService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> recordMood(PregnancyMood mood) async {
    final user = _client.auth.currentUser;
    if (user == null || _client.auth.currentSession == null) {
      throw StateError('Please log in before recording your mood.');
    }
    try {
      // Calendar day follows Malaysia time (UTC+08:00), not the device timezone.
      final malaysiaNow = DateTime.now().toUtc().add(const Duration(hours: 8));
      final day = '${malaysiaNow.year.toString().padLeft(4, '0')}-'
          '${malaysiaNow.month.toString().padLeft(2, '0')}-'
          '${malaysiaNow.day.toString().padLeft(2, '0')}';
      await _client.from('pregnancy_mood_records').upsert({
        'user_id': user.id,
        'mood_date': day,
        'mood': mood.name,
      }, onConflict: 'user_id,mood_date');
      debugPrint('[PregnancyMoodService] Mood record saved successfully');
    } on PostgrestException catch (e) {
      debugPrint('[PregnancyMoodService] Database error code=${e.code}');
      rethrow;
    } catch (e) {
      debugPrint('[PregnancyMoodService] Save failed type=${e.runtimeType}');
      rethrow;
    }
  }
}
