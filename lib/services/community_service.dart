import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/community_model.dart';

class CommunityService {
  final SupabaseClient db = Supabase.instance.client;
  String get uid =>
      db.auth.currentUser?.id ?? (throw StateError('Please sign in first'));
  Future<bool> allowed() async => await db.rpc('momease_is_pregnant') == true;
  Future<Map<String, Map<String, dynamic>>> authors(
    Iterable<String> ids,
  ) async {
    if (ids.isEmpty) return {};
    final rows = await db.rpc(
      'momease_author_cards',
      params: {'ids': ids.toSet().toList()},
    );
    return {
      for (final x in rows as List)
        x['user_id'].toString(): Map<String, dynamic>.from(x),
    };
  }

  Future<List<CommunityPost>> posts() async {
    final rows = await db
        .from('community_posts')
        .select()
        .eq('status', 'visible')
        .order('created_at', ascending: false)
        .limit(100);
    final result = (rows as List)
        .map((x) => CommunityPost.fromJson(x))
        .toList();
    if (result.isEmpty) return result;
    final ids = result.map((p) => p.id).toList();
    final likes = await db
        .from('post_likes')
        .select('post_id,user_id')
        .inFilter('post_id', ids);
    final comments = await db
        .from('post_comments')
        .select('post_id')
        .inFilter('post_id', ids);
    final authorData = await authors(
      result.where((p) => !p.anonymous).map((p) => p.authorId),
    );
    for (final p in result) {
      p.likes = likes.where((x) => x['post_id'] == p.id).length;
      p.comments = comments.where((x) => x['post_id'] == p.id).length;
      p.liked = likes.any((x) => x['post_id'] == p.id && x['user_id'] == uid);
      if (!p.anonymous) {
        p.authorName = authorData[p.authorId]?['display_name'] ?? 'Mama';
        p.avatar = authorData[p.authorId]?['avatar_url'];
      } else {
        p.authorName = 'MomEase Mama';
      }
    }
    return result;
  }

  Future<void> create(
    String text,
    List<String> paths,
    bool anonymous, {
    String title = '',
    String? videoPath,
  }) async {
    await db.from('community_posts').insert({
      'created_by_user_id': uid,
      'content': text.trim(),
      'title': title.trim(),
      'image_paths': paths,
      'video_path': videoPath,
      'is_anonymous': anonymous,
    });
  }

  Future<void> like(CommunityPost post) async {
    if (post.liked) {
      await db
          .from('post_likes')
          .delete()
          .eq('post_id', post.id)
          .eq('user_id', uid);
    } else {
      await db.from('post_likes').insert({'post_id': post.id, 'user_id': uid});
    }
  }

  Future<List<CommunityComment>> getComments(String postId) async {
    final rows = await db
        .from('post_comments')
        .select()
        .eq('post_id', postId)
        .order('created_at');
    final items = (rows as List)
        .map((x) => CommunityComment.fromJson(x))
        .toList();
    final names = await authors(items.map((e) => e.authorId));
    for (final c in items) {
      c.authorName = names[c.authorId]?['display_name'] ?? 'Mama';
    }
    return items;
  }

  Future<void> comment(String postId, String text) async {
    if (text.trim().isEmpty || text.trim().length > 1000) {
      throw ArgumentError('Comment must contain 1–1000 characters');
    }
    await db
      .from('post_comments')
      .insert({'post_id': postId, 'user_id': uid, 'comment': text.trim()});
  }
  Future<void> report(String postId, String reason, String details) async {
      final owner = await db.from('community_posts').select('created_by_user_id').eq('post_id',postId).single();
      if (owner['created_by_user_id'] == uid) throw StateError('You cannot report your own post');
      await db.from('post_reports').insert({
        'post_id': postId,
        'reporter_user_id': uid,
        'reason': reason,
        'details': details.trim(),
      });
  }
  Future<List<CentreMention>> centres() async {
    final rows = await db.rpc('momease_centre_names');
    return (rows as List)
        .map(
          (x) => CentreMention(
            (x['centre_id'] as num).toInt(),
            x['name'].toString(),
          ),
        )
        .toList();
  }

  Future<String> signedImage(String path) async =>
      db.storage.from('community-post-images').createSignedUrl(path, 3600);
  Future<String> upload(Uint8List bytes, String ext) async {
    final safeExt = ext.toLowerCase() == 'png'
        ? 'png'
        : ext.toLowerCase() == 'webp'
        ? 'webp'
        : 'jpg';
    final path =
        '$uid/${DateTime.now().microsecondsSinceEpoch}_${bytes.length}.$safeExt';
    await db.storage
        .from('community-post-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: 'image/${safeExt == 'jpg' ? 'jpeg' : safeExt}',
            upsert: false,
          ),
        );
    return path;
  }

  Future<void> removeImage(String path) async =>
      db.storage.from('community-post-images').remove([path]);

  Future<Map<String,dynamic>> currentAuthor() async {
    final row=await db.from('user_accounts').select('full_name,avatar_url').eq('user_id',uid).single();
    return Map<String,dynamic>.from(row);
  }
  Future<void> recordView(String postId) async {
    await db.rpc('community_record_view',params:{'p_post_id':postId});
  }
  Future<int> ownViews(String postId) async {
    final n=await db.rpc('community_own_view_count',params:{'p_post_id':postId});
    return (n as num).toInt();
  }
  Future<String> uploadVideo(Uint8List bytes) async {
    if(bytes.length>30*1024*1024) throw StateError('Video must be under 30 MB');
    final path='$uid/${DateTime.now().microsecondsSinceEpoch}.mp4';
    await db.storage.from('community-post-videos').uploadBinary(path,bytes,
      fileOptions:const FileOptions(contentType:'video/mp4',upsert:false));
    return path;
  }
  Future<String> signedVideo(String path) =>
    db.storage.from('community-post-videos').createSignedUrl(path,3600);
  Future<void> removeVideo(String path) async =>
    db.storage.from('community-post-videos').remove([path]);
  Future<void> deleteOwnPost(String postId) async {
    final rows = await db.from('community_posts').delete().eq('post_id',postId).eq('created_by_user_id',uid).select('post_id');
    if (rows.isEmpty) throw StateError('Post could not be deleted. Check ownership and permissions.');
  }
  Future<void> updateOwnPost(String postId, {required String title, required String content}) async {
    final t = title.trim();
    final c = content.trim();
    if (t.isEmpty || t.length > 120 || c.isEmpty || c.length > 500) {
      throw ArgumentError('Title must be 1–120 characters and content 1–500 characters.');
    }
    final rows = await db.from('community_posts').update({
      'title': t,
      'content': c,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('post_id', postId).eq('created_by_user_id', uid).select('post_id');
    if (rows.isEmpty) throw StateError('Post could not be updated. Check ownership and permissions.');
  }

}
