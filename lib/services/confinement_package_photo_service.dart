import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class ConfinementPackagePhotoService {
  final SupabaseClient _db = Supabase.instance.client;
  Future<String> upload(Uint8List bytes, String name) async {
    final user = _db.auth.currentUser;
    if (user == null) throw StateError('Sign in again.');
    final extension = name.toLowerCase().split('.').last;
    const types = {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp'};
    final mime = types[extension];
    if (mime == null || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw StateError('Choose a JPG, PNG or WEBP photo up to 5 MB.');
    }
    final path = 'provider-packages/${user.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _db.storage.from('confinement-centres').uploadBinary(path, bytes,
      fileOptions: FileOptions(upsert: false, contentType: mime));
    return path;
  }
}
