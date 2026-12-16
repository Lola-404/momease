import 'dart:developer' as developer;
import 'package:supabase_flutter/supabase_flutter.dart';

class EducationComment {
  final String id, resourceId, userId, body;
  final DateTime createdAt;
  final String displayName, avatarUrl;

  const EducationComment({
    required this.id, required this.resourceId, required this.userId,
    required this.body, required this.createdAt,
    this.displayName = 'MomEase member', this.avatarUrl = '',
  });

  factory EducationComment.fromJson(Map<String, dynamic> j,
      {String displayName = 'MomEase member', String avatarUrl = ''}) {
    return EducationComment(
      id: '${j['comment_id']}',
      resourceId: '${j['resource_id']}',
      userId: '${j['user_id']}',
      body: '${j['body'] ?? ''}',
      createdAt: DateTime.tryParse('${j['created_at'] ?? ''}') ?? DateTime.now(),
      displayName: displayName, avatarUrl: avatarUrl,
    );
  }
}

class EducationCommentService {
  final SupabaseClient db = Supabase.instance.client;
  static final RegExp _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  void _validateResource(String id) {
    if (!_uuid.hasMatch(id)) throw ArgumentError('Invalid resource ID');
  }

  // Read public-facing comment author details through the existing restricted
  // RPC. This does not query other users' private account data directly.
  Future<Map<String, ({String name, String avatar})>> _profiles(
      Iterable<String> ids) async {
    final validIds = ids.where(_uuid.hasMatch).toSet().toList();
    final profiles = <String, ({String name, String avatar})>{};
    if (validIds.isEmpty) return profiles;

    final session = db.auth.currentSession;
    developer.log(
      'Comment profile lookup started: authors=${validIds.length}, '
      'signedIn=${db.auth.currentUser != null}, '
      'sessionAvailable=${session != null}, '
      'sessionExpired=${session?.isExpired ?? true}',
      name: 'MomEase.Learn.Comments',
    );

    try {
      final response = await db.rpc(
        'get_education_comment_profiles',
        params: {'p_user_ids': validIds},
      );
      if (response is! List) {
        developer.log(
          'Comment profile RPC returned unexpected type: ${response.runtimeType}',
          name: 'MomEase.Learn.Comments',
        );
      } else {
        for (final value in response) {
          if (value is! Map) continue;
          final row = Map<String, dynamic>.from(value);
          final id = (row['user_id'] ?? '').toString().trim().toLowerCase();
          if (!validIds.contains(id)) continue;
          final name = (row['full_name'] ?? '').toString().trim();
          final avatar = (row['avatar_url'] ?? '').toString().trim();
          profiles[id] = (name: name, avatar: avatar);
        }
      }
      developer.log(
        'Comment profile RPC resolved ${profiles.length}/${validIds.length} authors',
        name: 'MomEase.Learn.Comments',
      );
    } on PostgrestException catch (error, stackTrace) {
      developer.log(
        'Comment profile RPC failed: PostgrestException code=${error.code}',
        name: 'MomEase.Learn.Comments',
        stackTrace: stackTrace,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Comment profile RPC failed: ${error.runtimeType}',
        name: 'MomEase.Learn.Comments',
        stackTrace: stackTrace,
      );
    }

    // The author who is currently signed in may read their own profile via
    // the existing self-profile RLS rule. Only use this as a fallback when
    // the RPC left their profile incomplete.
    await _addCurrentUserProfile(profiles, validIds);
    return profiles;
  }

  Future<void> _addCurrentUserProfile(
    Map<String, ({String name, String avatar})> profiles,
    List<String> requestedIds,
  ) async {
    final user = db.auth.currentUser;
    if (user == null) return;
    final currentId = user.id.toLowerCase();
    if (!requestedIds.contains(currentId)) return;
    final previous = profiles[currentId];
    if (previous != null &&
        previous.name.isNotEmpty && previous.avatar.isNotEmpty) {
      return;
    }
    try {
      final row = await db.from('user_accounts')
          .select('full_name,avatar_url')
          .eq('user_id', user.id)
          .maybeSingle();
      final name = (row?['full_name'] ?? '').toString().trim();
      final avatar = (row?['avatar_url'] ?? '').toString().trim();
      // Auth metadata is a fallback only for the signed-in account, not a
      // method for accessing other users' details.
      final metadata = user.userMetadata ?? <String, dynamic>{};
      final metadataName = (metadata['full_name'] ?? '').toString().trim();
      final metadataAvatar = (metadata['avatar_url'] ?? '').toString().trim();
      profiles[currentId] = (
        name: name.isNotEmpty ? name :
            (previous?.name.isNotEmpty == true ? previous!.name : metadataName),
        avatar: avatar.isNotEmpty ? avatar :
            (previous?.avatar.isNotEmpty == true ? previous!.avatar : metadataAvatar),
      );
      developer.log(
        'Current-user comment profile checked: namePresent=${profiles[currentId]!.name.isNotEmpty}, '
        'avatarPresent=${profiles[currentId]!.avatar.isNotEmpty}',
        name: 'MomEase.Learn.Comments',
      );
    } catch (error, stackTrace) {
      developer.log(
        'Current-user comment profile lookup failed: ${error.runtimeType}',
        name: 'MomEase.Learn.Comments',
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<EducationComment>> load(String resourceId) async {
    _validateResource(resourceId);
    try {
      final rows = await db.from('educational_resource_comments')
          .select('comment_id,resource_id,user_id,body,created_at')
          .eq('resource_id', resourceId)
          .order('created_at', ascending: false)
          .limit(100);
      final data = (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final profiles = await _profiles(data.map((e) => '${e['user_id']}'));
      developer.log(
        'Comment rendering: total=${data.length}, profiles=${profiles.length}, '
        'missing=${data.where((row) => !profiles.containsKey('${row['user_id']}'.toLowerCase())).length}',
        name: 'MomEase.Learn.Comments',
      );
      return data.map((row) {
        final p = profiles['${row['user_id']}'.toLowerCase()];
        return EducationComment.fromJson(row,
          displayName: p?.name.isNotEmpty == true ? p!.name : 'MomEase member',
          avatarUrl: p?.avatar ?? '');
      }).toList();
    } catch (e, st) {
      developer.log('Comments load failed', name: 'MomEase.Learn.Comments',
        error: e.runtimeType, stackTrace: st);
      rethrow;
    }
  }

  Future<EducationComment> add(String resourceId, String body) async {
    _validateResource(resourceId);
    final text = body.trim();
    if (text.isEmpty || text.length > 1000) {
      throw ArgumentError('Comment must be 1–1000 characters');
    }
    final user = db.auth.currentUser;
    if (user == null) throw StateError('Sign in to comment');
    try {
      final row = await db.from('educational_resource_comments').insert({
        'resource_id': resourceId,
        'user_id': user.id,
        'body': text,
      }).select('comment_id,resource_id,user_id,body,created_at').single();
      final profiles = await _profiles([user.id]);
      final p = profiles[user.id.toLowerCase()];
      developer.log('Comment submitted', name: 'MomEase.Learn.Comments');
      return EducationComment.fromJson(Map<String, dynamic>.from(row),
        displayName: p?.name.isNotEmpty == true ? p!.name : 'MomEase member',
        avatarUrl: p?.avatar ?? '');
    } catch (e, st) {
      developer.log('Comment submit failed', name: 'MomEase.Learn.Comments',
        error: e.runtimeType, stackTrace: st);
      rethrow;
    }
  }
}
