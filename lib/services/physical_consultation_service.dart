import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PhysicalConsultationService {
  PhysicalConsultationService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  void log(String event, [Object? code]) {
    if (kDebugMode) debugPrint('[PhysicalConsultation] event=$event code=${code ?? "ok"}');
  }
  Future<dynamic> _rpc(String name, [Map<String,dynamic>? params]) async {
    try {
      if (_client.auth.currentUser == null) throw StateError('Sign in required');
      final result = await _client.rpc(name, params: params);
      log(name);
      return result;
    } on PostgrestException catch(e) { log(name, e.code); rethrow; }
    catch(e) { log(name,e.runtimeType); rethrow; }
  }
  Future<List<Map<String,dynamic>>> _list(String name) async =>
      (await _rpc(name) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  Future<Map<String,dynamic>> ownProfile() async {
    final id=_client.auth.currentUser?.id;
    if(id==null) throw StateError('Sign in required');
    return Map<String,dynamic>.from(await _client.from('user_accounts').select('full_name,phone_number').eq('user_id',id).single());
  }
  Future<List<Map<String,dynamic>>> doctors()=>_list('physical_list_doctors');
  Future<List<Map<String,dynamic>>> slots()=>_list('physical_list_slots');
  Future<List<Map<String,dynamic>>> appointments()=>_list('physical_list_appointments');
  Future<void> addSlot(DateTime day,int hour,int minute) async {
    if (!const [9,10,11,13,14,15,16,17].contains(hour)||!const [0,30].contains(minute)) throw const FormatException('Choose a valid time.');
    final date='${day.year.toString().padLeft(4,'0')}-${day.month.toString().padLeft(2,'0')}-${day.day.toString().padLeft(2,'0')}';
    await _rpc('physical_add_slot',{'p_day':date,'p_hour':hour,'p_minute':minute});
  }
  Future<void> addSlots(DateTime day,List<int> minutes) async {
    if(minutes.isEmpty||minutes.length>16||minutes.toSet().length!=minutes.length||minutes.any((m)=>!const [9,10,11,13,14,15,16,17].contains(m~/60)||!const [0,30].contains(m%60)))throw const FormatException('Choose valid time slots.');
    final date='${day.year.toString().padLeft(4,'0')}-${day.month.toString().padLeft(2,'0')}-${day.day.toString().padLeft(2,'0')}';
    await _rpc('physical_add_slots',{'p_day':date,'p_minutes':minutes});
  }
  Future<void> removeSlot(int id) async { await _rpc('physical_remove_slot',{'p_slot':id}); }
  String _day(DateTime day)=>'${day.year.toString().padLeft(4,'0')}-${day.month.toString().padLeft(2,'0')}-${day.day.toString().padLeft(2,'0')}';
  Future<List<Map<String,dynamic>>> adminSchedule(DateTime day) async =>
      (await _rpc('physical_admin_schedule',{'p_day':_day(day)}) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  Future<Map<String,dynamic>> adminAddDay(DateTime day,List<int> doctors) async {
    if(doctors.isEmpty||doctors.length>100||doctors.toSet().length!=doctors.length||doctors.any((d)=>d<=0))throw const FormatException('Select doctors.');
    return Map<String,dynamic>.from(await _rpc('physical_admin_add_day',{'p_day':_day(day),'p_doctors':doctors}) as Map);
  }
  Future<int> removeDay(DateTime day,{int? doctorId}) async {
    if(doctorId!=null&&doctorId<=0)throw const FormatException('Select a doctor.');
    return (await _rpc('physical_remove_day',{'p_day':_day(day),'p_doctor':doctorId}) as num).toInt();
  }
  Future<List<Map<String,dynamic>>> adminBranches() async =>
    (await _client.from('hospital_branches').select('id,hospital_name,state,city').eq('is_active',true).order('hospital_name') as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  Future<List<Map<String,dynamic>>> adminBooked(DateTime day,int doctorId) async =>
    (await _rpc('physical_admin_booked',{'p_day':_day(day),'p_doctor':doctorId}) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  Future<void> cancel(int id) async { await _rpc('physical_cancel',{'p_appointment':id}); }
  Future<int> removeSelected(List<int> ids) async => (await _rpc('physical_remove_selected',{'p_slots':ids}) as num).toInt();
  Future<int> book(int slot,String reason) async {
    if(reason.trim().isEmpty||reason.trim().length>500) throw const FormatException('Enter a reason (1–500 characters).');
    return (await _rpc('physical_book',{'p_slot':slot,'p_reason':reason.trim()}) as num).toInt();
  }
  Future<void> complete(int id,String notes,String advice,String type,String details) async {
    if(notes.trim().isEmpty||notes.trim().length>5000||advice.trim().isEmpty||advice.trim().length>5000||details.trim().length>3000||!const ['continued_monitoring','physical_clinic_visit'].contains(type)) throw const FormatException('Complete all consultation fields.');
    await _rpc('physical_complete',{'p_appointment':id,'p_notes':notes.trim(),'p_advice':advice.trim(),'p_follow_type':type,'p_follow_details':details.trim()});
  }
}
