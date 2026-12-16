import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminReportingService {
  Future<Map<String, dynamic>> load({int months = 3}) async {
    if (![1, 3, 6, 12].contains(months)) throw ArgumentError('Invalid reporting period');
    final db = Supabase.instance.client;
    if (db.auth.currentUser == null) throw StateError('Sign in required');
    try {
      final result = await db.rpc('admin_management_report', params: {'p_months': months});
      return Map<String, dynamic>.from(result as Map);
    } catch (e) {
      debugPrint('[AdminReporting] load_failed ${e.runtimeType}');
      rethrow;
    }
  }
}
