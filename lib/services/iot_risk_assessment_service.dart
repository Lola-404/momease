import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores only the latest experimental wearable screening result.
class IotRiskAssessmentService {
  static const levels = {'Normal', 'Moderate Risk', 'High Risk', 'Insufficient Data'};
  static const staleAfter = Duration(minutes: 15);
  final SupabaseClient _client = Supabase.instance.client;

  Future<void> save(String level, DateTime assessedAt, String userId) async {
    if (!levels.contains(level) || _client.auth.currentUser?.id != userId) {
      throw StateError('Invalid assessment session.');
    }
    await _client.rpc('save_iot_risk_assessment', params: {
      'p_risk_level': level,
      'p_assessed_at': assessedAt.toUtc().toIso8601String(),
    }).timeout(const Duration(seconds: 15));
  }

  static bool isStale(DateTime? assessedAt) => assessedAt != null &&
      DateTime.now().difference(assessedAt) > staleAfter;
}
