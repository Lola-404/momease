import 'package:supabase_flutter/supabase_flutter.dart';
import 'care_notification_service.dart';

class MedicationService {
  static final db = Supabase.instance.client;
  static String get uid => db.auth.currentUser!.id;
  static Future<List<Map<String,dynamic>>> list() async => List<Map<String,dynamic>>.from(await db.from('medication_reminders').select().eq('user_id',uid).order('scheduled_at'));
  static Future<void> save(String? id, String name,String dose,DateTime at) async {
    await db.rpc('medication_save',params:{'p_id':id,'p_name':name,'p_dose':dose,'p_at':at.toUtc().toIso8601String()});
    CareNotificationService.refresh();
  }
  static Future<void> remove(String id) async {await db.rpc('medication_delete',params:{'p_id':id}); CareNotificationService.refresh();}
  static Future<void> confirm(String id) async {await db.rpc('medication_confirm',params:{'p_id':id}); CareNotificationService.refresh();}
  static Future<List<Map<String,dynamic>>> due() async => List<Map<String,dynamic>>.from(await db.rpc('medication_due'));
}
