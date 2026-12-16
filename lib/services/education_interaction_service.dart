import 'package:supabase_flutter/supabase_flutter.dart';

class EducationInteractionService {
  final SupabaseClient db = Supabase.instance.client;

  String get _userId {
    final user = db.auth.currentUser;
    if (user == null) throw StateError('Please sign in to continue.');
    return user.id;
  }

  Future<Set<String>> likedIds() async {
    final data = await db.from('educational_resource_likes')
        .select('resource_id').eq('user_id', _userId);
    return (data as List).map((e) => e['resource_id'].toString()).toSet();
  }

  Future<Set<String>> savedIds() async {
    final data = await db.from('educational_resource_bookmarks')
        .select('resource_id').eq('user_id', _userId);
    return (data as List).map((e) => e['resource_id'].toString()).toSet();
  }

  Future<bool> isLiked(String resourceId) async {
    final result = await db.from('educational_resource_likes')
        .select('resource_id').eq('resource_id', resourceId)
        .eq('user_id', _userId).maybeSingle();
    return result != null;
  }

  Future<bool> isSaved(String resourceId) async {
    final result = await db.from('educational_resource_bookmarks')
        .select('resource_id').eq('resource_id', resourceId)
        .eq('user_id', _userId).maybeSingle();
    return result != null;
  }

  Future<int> likeCount(String resourceId) async {
    final result = await db.from('educational_resource_likes')
        .select('resource_id').eq('resource_id', resourceId);
    return result.length;
  }

  Future<void> setLiked(String resourceId, bool value) async {
    if (value) {
      await db.from('educational_resource_likes')
          .upsert({'resource_id': resourceId, 'user_id': _userId});
    } else {
      await db.from('educational_resource_likes').delete()
          .eq('resource_id', resourceId).eq('user_id', _userId);
    }
  }

  Future<void> setSaved(String resourceId, bool value) async {
    if (value) {
      await db.from('educational_resource_bookmarks')
          .upsert({'resource_id': resourceId, 'user_id': _userId});
    } else {
      await db.from('educational_resource_bookmarks').delete()
          .eq('resource_id', resourceId).eq('user_id', _userId);
    }
  }
}
