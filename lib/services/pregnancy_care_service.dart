import 'package:supabase_flutter/supabase_flutter.dart';
import 'care_notification_service.dart';

class PregnancyCareData {
  const PregnancyCareData(this.due, this.today);
  final DateTime? due;
  final DateTime today;
  int? get remaining => due?.difference(today).inDays;
  int? get elapsed {
    final r=remaining;
    if(r==null||r>280||r< -14)return null;
    return 280-r;
  }
  int? get week => elapsed==null?null:elapsed!~/7;
  String get stage => week==null?'Not available':week!<14?'First Trimester':week!<28?'Second Trimester':'Third Trimester';
  String get weeksLabel => elapsed==null?'Pregnancy stage unavailable':'${week!} weeks + ${elapsed!%7} days';
  double? get progress => elapsed==null?null:(elapsed!/280).clamp(0.0,1.0).toDouble();
  static String dateLabel(DateTime? value) {
    if(value==null)return 'Not available';
    const months=['January','February','March','April','May','June','July','August','September','October','November','December'];
    return '${value.day} ${months[value.month-1]} ${value.year}';
  }
}

class PregnancyCareService {
  final db=Supabase.instance.client;
  Future<PregnancyCareData> load() async {
    final uid=db.auth.currentUser?.id;
    if(uid==null)throw StateError('Sign in required');
    final row=await db.from('pregnancy_profiles').select('expected_delivery_date').eq('user_id',uid).maybeSingle();
    if(db.auth.currentUser?.id!=uid)throw StateError('Session changed');
    final parsed=DateTime.tryParse(row?['expected_delivery_date']?.toString()??'');
    final now=CareNotificationService.malaysiaTime(DateTime.now());
    return PregnancyCareData(parsed==null?null:DateTime.utc(parsed.year,parsed.month,parsed.day),DateTime.utc(now.year,now.month,now.day));
  }
  Future<bool> stageSharing() async {
    final uid=db.auth.currentUser?.id;
    if(uid==null)throw StateError('Sign in required');
    final row=await db.from('care_stage_preferences').select('enabled').eq('user_id',uid).maybeSingle();
    if(db.auth.currentUser?.id!=uid)throw StateError('Session changed');
    return row?['enabled']!=false;
  }
  Future<bool> bookingReminders() async {
    final uid=db.auth.currentUser?.id;
    if(uid==null)throw StateError('Sign in required');
    final row=await db.from('care_stage_preferences').select('booking_reminders').eq('user_id',uid).maybeSingle();
    if(db.auth.currentUser?.id!=uid)throw StateError('Session changed');
    return row?['booking_reminders']!=false;
  }
  Future<void> savePreferences({required bool booking,required bool stage}) async {
    await db.rpc('care_save_preferences',params:{'p_booking':booking,'p_stage':stage});
  }
  Future<void> setBookingReminders(bool enabled) async {
    await db.rpc('care_set_booking_reminders',params:{'p_enabled':enabled});
  }
  Future<List<Map<String,dynamic>>> caregivers() async {
    final uid=db.auth.currentUser?.id;
    if(uid==null)throw StateError('Sign in required');
    final rows=await db.rpc('care_list_linked_caregivers');
    if(db.auth.currentUser?.id!=uid)throw StateError('Session changed');
    return List<Map<String,dynamic>>.from(rows as List);
  }
  Future<void> setCaregiverPermission(String caregiverId,bool enabled) async {
    if(!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(caregiverId))throw const FormatException('Invalid caregiver.');
    await db.rpc('care_set_caregiver_permission',params:{'p_caregiver':caregiverId,'p_granted':enabled});
  }
  Future<void> setStageSharing(bool enabled) async {
    await db.rpc('care_set_stage_sharing',params:{'p_enabled':enabled});
  }
}
