import 'dart:math';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/education_model.dart';

class AdminEducationService {
  final SupabaseClient _db = Supabase.instance.client;
  Future<void> _authorize() async {
    if (_db.auth.currentUser == null ||
        await _db.rpc('education_is_admin') != true) {
      throw StateError('Admin access required');
    }
  }
  Future<List<EducationResource>> load() async {
    await _authorize();
    final rows = await _db.from('educational_resources').select().order('updated_at', ascending: false);
    return rows.map((r) => EducationResource.fromJson(r)).toList();
  }
  Future<String> uploadCover(Uint8List bytes, String extension) async {
    await _authorize();
    const mime = {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp'};
    if (bytes.isEmpty || bytes.length > 5242880 || !mime.containsKey(extension)) {
      throw ArgumentError('Invalid cover');
    }
    final random = Random.secure();
    final token = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    final path = 'resources/${_db.auth.currentUser!.id}/$token.$extension';
    final bucket = _db.storage.from('education-cover');
    await bucket.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime[extension]!, upsert: false));
    return bucket.getPublicUrl(path);
  }
  Future<void> save(String? id, Map<String,dynamic> values) async {
    await _authorize();
    final payload = Map<String,dynamic>.from(values);
    if (id == null) {
      payload['created_by_user_id'] = _db.auth.currentUser!.id;
      await _db.from('educational_resources').insert(payload).select('resource_id').single();
    } else {
      await _db.from('educational_resources').update(payload).eq('resource_id', id).select('resource_id').single();
    }
  }
  Future<void> changeStatus(String id, String from, String to) async {
    await _authorize();
    await _db.from('educational_resources').update({'status':to}).eq('resource_id',id).eq('status',from).select('resource_id').single();
  }
}
