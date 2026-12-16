import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// All private writes happen through validated database RPCs or a server-side
/// PayPal function. Never put PayPal secrets or medical data in app logs.
class TeleconsultationService {
  TeleconsultationService({SupabaseClient? client})
      : client = client ?? Supabase.instance.client;
  final SupabaseClient client;

  void log(String event, {Object? code}) {
    if (kDebugMode) debugPrint('[Teleconsultation] event=$event${code == null ? '' : ' code=$code'}');
  }

  Future<String> role() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw StateError('Please sign in again.');
    final data = await client.from('user_accounts').select('role,status').eq('user_id', uid).single();
    if (data['status'] != 'active') throw StateError('Your account is inactive.');
    final value = data['role']?.toString() ?? '';
    if (!['doctor', 'caregiver', 'pregnant_woman'].contains(value)) {
      throw StateError('Teleconsultation is unavailable for your role.');
    }
    return value;
  }

  List<Map<String, dynamic>> _rows(Object? value) =>
      value is List ? value.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];

  Future<List<Map<String, dynamic>>> slots() async {
    log('slots_load_start');
    final result = _rows(await client.rpc('tele_list_slots'));
    log('slots_loaded', code: result.length);
    return result;
  }

  Future<List<Map<String, dynamic>>> bookings() async {
    log('bookings_load_start');
    final result = _rows(await client.rpc('tele_list_bookings'));
    log('bookings_loaded', code: result.length);
    return result;
  }

  Future<Map<String, dynamic>> patientHealth(int bookingId) async {
    final result = await client.rpc('tele_patient_health', params: {'p_booking': bookingId});
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> addSlot(DateTime date, int hour) async {
    if (![9, 10, 11, 13, 14, 15, 16, 17].contains(hour)) throw FormatException('Invalid consultation hour.');
    final day = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await client.rpc('tele_add_slot', params: {'p_day': day, 'p_hour': hour});
    log('slot_added');
  }

  Future<void> addSlots(DateTime day, List<int> hours) async {
    const allowed = {9,10,11,13,14,15,16,17};
    if(hours.isEmpty || hours.length>8 || hours.toSet().length!=hours.length ||
      hours.any((h)=>!allowed.contains(h))) {
      throw const FormatException('Select one or more valid time slots.');
    }
    final date='${day.year.toString().padLeft(4,'0')}-'
      '${day.month.toString().padLeft(2,'0')}-'
      '${day.day.toString().padLeft(2,'0')}';
    await client.rpc('tele_add_slots',params:{'p_day':date,'p_hours':hours});
    log('bulk_availability_saved',code:hours.length);
  }

  /// Atomic multi-day availability: server validates every date/hour and
  /// skips existing slots without deleting or altering confirmed bookings.
  Future<int> addSchedule(Map<String,List<int>> schedule) async {
    const allowed={9,10,11,13,14,15,16,17};
    if(schedule.isEmpty||schedule.length>31||schedule.values.any((hours)=>
      hours.isEmpty||hours.toSet().length!=hours.length||hours.any((h)=>!allowed.contains(h)))){
      throw const FormatException('Invalid availability schedule.');
    }
    final slots=[for(final day in schedule.entries)
      for(final hour in day.value){'day':day.key,'hour':hour}];
    final count=await client.rpc('tele_add_schedule',params:{'p_slots':slots});
    log('multi_day_availability_saved',code:(count as num).toInt());
    return count.toInt();
  }

  Future<Map<String,dynamic>> draft(int bookingId) async =>
    Map<String,dynamic>.from(await client.rpc('tele_get_draft',
      params:{'p_booking':bookingId}) as Map);

  Future<Map<String,dynamic>> avatars(int bookingId) async =>
    Map<String,dynamic>.from(await client.rpc('tele_booking_avatars',
      params:{'p_booking':bookingId}) as Map);

  Future<void> saveDraft(int id,String field,String value) async {
    if(!{'consultation_notes','advice_plan','follow_up'}.contains(field)) {
      throw const FormatException('Invalid record section.');
    }
    final clean=value.trim();
    if(clean.length>(field=='follow_up'?3000:5000)) {
      throw const FormatException('Note exceeds maximum length.');
    }
    await client.rpc('tele_save_draft',params:{
      'p_booking':id,'p_field':field,'p_value':clean});
    log('consultation_draft_saved');
  }

  Future<void> completeDraft(int bookingId) async {
    await client.rpc('tele_complete_draft',params:{'p_booking':bookingId});
    log('consultation_finalised');
  }

  Future<void> removeSlot(int slotId) async {
    await client.rpc('tele_remove_slot', params: {'p_slot': slotId});
    log('slot_removed');
  }

  Future<int> holdSlot(int slotId) async {
    final result = await client.rpc('tele_hold_slot', params: {'p_slot': slotId});
    final id = (result as num).toInt();
    log('slot_held');
    return id;
  }

  Future<void> cancelHold(int bookingId) async {
    await client.rpc('tele_cancel_hold', params: {'p_booking': bookingId});
    log('hold_cancelled');
  }

  Future<Map<String, dynamic>> paypal(int bookingId, String action) async {
    if (!['create', 'capture'].contains(action)) throw ArgumentError('Invalid payment action');
    final result = await client.functions.invoke('tele-paypal', body: {'booking_id': bookingId, 'action': action});
    if (result.status != 200) {
      final details = result.data;
      throw StateError(details is Map ? (details['error']?.toString() ?? 'Payment failed') : 'Payment failed');
    }
    final data = Map<String, dynamic>.from(result.data as Map);
    if (data['error'] != null) throw StateError(data['error'].toString());
    log('paypal_$action');
    return data;
  }

  Future<void> setMeet(int bookingId, String url) async {
    final clean = url.trim();
    if (!RegExp(r'^https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}(?:[/?#].*)?$').hasMatch(clean)) {
      throw const FormatException('Enter a valid Google Meet URL, e.g. https://meet.google.com/abc-defg-hij');
    }
    await client.rpc('tele_set_meet', params: {'p_booking': bookingId, 'p_url': clean});
    log('meeting_link_saved');
  }

  Future<void> complete(int bookingId, String notes, String advice, String followUp) async {
    if (notes.trim().length < 10 || notes.trim().length > 5000 ||
        advice.trim().length < 10 || advice.trim().length > 5000 ||
        followUp.trim().length < 5 || followUp.trim().length > 3000) {
      throw const FormatException('Notes and advice: 10–5000 characters. Follow-up: 5–3000 characters.');
    }
    await client.rpc('tele_complete', params: {
      'p_booking': bookingId, 'p_notes': notes.trim(),
      'p_advice': advice.trim(), 'p_followup': followUp.trim(),
    });
    log('consultation_completed');
  }

  Future<double> price() async {
    final row = await client.from('tele_settings').select('price_myr').eq('id', 1).single();
    return (row['price_myr'] as num).toDouble();
  }

  Future<List<Map<String, dynamic>>> notifications() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await client.from('tele_notifications').select('id,title,body,created_at,read_at').eq('user_id',uid)
        .order('created_at',ascending:false).limit(30);
    return _rows(rows);
  }
}
