import 'package:supabase_flutter/supabase_flutter.dart';

class PregnantConfinementService {
  final SupabaseClient _db = Supabase.instance.client;
  Future<List<Map<String, dynamic>>> centres() => _list('conf_browse_centres');
  Future<List<Map<String, dynamic>>> bookings() => _list('conf_my_bookings');
  Future<List<Map<String, dynamic>>> _list(String name) async {
    final result = await _db.rpc(name) as List;
    return result.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
  Future<String> create(String package, String date) async =>
      (await _db.rpc('conf_booking_create', params: {'p_package': package, 'p_start': date})).toString();
  Future<void> cancel(String id) async {
    await _db.rpc('conf_cancel_unpaid', params: {'p_booking': id});
  }
  Future<Map<String, dynamic>> paypal(String id, String action) async {
    final response = await _db.functions.invoke('confinement-paypal', body: {'booking_id': id, 'action': action});
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status != 200 || data['error'] != null) throw StateError('Payment request failed');
    return data;
  }
}
