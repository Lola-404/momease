import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class PinkBookService {
  final SupabaseClient _client = Supabase.instance.client;
  static const bucket = 'pink-book-scans';
  String? get currentUser => _client.auth.currentUser?.id;
  static List<Map<String, dynamic>> rows(dynamic value) =>
      (value as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  Future<void> _resolveAvatar(Map<String,dynamic> row) async {
    final path = row['avatar_path'];
    final patient = row['patient_id'];
    if (path is! String || patient is! String || !path.startsWith('$patient/')) return;
    try {
      row['avatar_url'] = await _client.storage.from('profile-avatars').createSignedUrl(path, 3600);
    } catch (_) {
      // Avatar failure must not prevent access to clinical information.
    }
  }
  Future<List<Map<String,dynamic>>> patients() async {
    final result = rows(await _client.rpc('pink_book_patients'));
    // Limit concurrent signed URL requests on mobile.
    for (var i = 0; i < result.length; i += 8) {
      await Future.wait(result.skip(i).take(8).map(_resolveAvatar));
    }
    return result;
  }
  Future<String> appointmentPatient(int id) async => (await _client.rpc('pink_book_appointment_patient',params:{'p_appointment':id})).toString();
  Future<Map<String,dynamic>> report(String? patient) async {
    final result = Map<String,dynamic>.from(await _client.rpc('pink_book_report',params:{'p_patient':patient}) as Map);
    await _resolveAvatar(result);
    return result;
  }
  Future<void> saveProfile(String patient,Map<String,dynamic> values) async {await _client.rpc('pink_book_save_profile',params:{'p_patient':patient,'p_values':values});}
  Future<String> saveVisit(int appointment,Map<String,dynamic> values) async => (await _client.rpc('pink_book_save_visit',params:{'p_appointment':appointment,'p_values':values})).toString();
  Future<List<String>> scans(String visit) async => (await _client.storage.from(bucket).list(path:visit)).where((f)=>f.name!='.emptyFolderPlaceholder').map((f)=>'$visit/${f.name}').toList();
  Future<void> upload(String visit,String name,Uint8List bytes) async {
    final ext=name.split('.').last.toLowerCase();
    final mime=ext=='pdf'?'application/pdf':ext=='png'?'image/png':'image/jpeg';
    final path='$visit/ultrasound_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from(bucket).uploadBinary(path,bytes,fileOptions:FileOptions(contentType:mime,upsert:false));
  }
  Future<String> scanUrl(String path) => _client.storage.from(bucket).createSignedUrl(path,60);
}
