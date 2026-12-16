import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A single inbox entry, independent of the source table. No medical content is logged.
class CareNotice {
  const CareNotice({
    required this.source,
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    required this.read,
    this.bookingId,
    this.confinementBookingId,
    this.confinementRequestId,
    this.sosId,
    this.appointmentStart,
  });

  final String source;
  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime createdAt;
  final bool read;
  final int? bookingId;
  final String? confinementBookingId, confinementRequestId;
  final String? sosId;
  final DateTime? appointmentStart;

  bool get hasDetails => confinementBookingId != null || sosId != null || bookingId != null || source == 'tele' || source == 'symptom' || source == 'medication';
  String get key => '$source:$id';

  CareNotice markedRead() => CareNotice(
    source: source,
    id: id,
    title: title,
    body: body,
    type: type,
    createdAt: createdAt,
    read: true,
    bookingId: bookingId,
    confinementBookingId: confinementBookingId,
    confinementRequestId: confinementRequestId,
    sosId: sosId,
    appointmentStart: appointmentStart,
  );

  factory CareNotice.fromRow(String source, Map<String, dynamic> r) {
    final raw = r['created_at'];
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) throw const FormatException('Invalid notification timestamp.');
    final id = (r['id'] ?? r['notification_id'])?.toString();
    if (id == null || id.isEmpty) {
      throw const FormatException('Missing notification identifier.');
    }
    return CareNotice(
      source: source,
      id: id,
      title: r['title']?.toString() ?? 'Notification',
      body: (r['body'] ?? r['message'])?.toString() ?? '',
      type: r['type']?.toString() ?? (source == 'tele' ? 'teleconsultation' : 'general'),
      createdAt: date,
      read: r['read_at'] != null || r['is_read'] == true,
      confinementBookingId: r['confinement_booking_id']?.toString(),
      confinementRequestId: r['confinement_request_id']?.toString(),
      bookingId: int.tryParse(r['booking_id']?.toString() ?? ''),
      sosId: r['sos_alert_id']?.toString(),
      appointmentStart: DateTime.tryParse(r['appointment_start']?.toString() ?? ''),
    );
  }
}

class CareInboxResult {
  const CareInboxResult(this.items, this.failedSources);
  final List<CareNotice> items;
  final List<String> failedSources;
}

class CareNotificationService {
  CareNotificationService({SupabaseClient? client})
      : db = client ?? Supabase.instance.client;

  final SupabaseClient db;

  static final changes = ValueNotifier<int>(0);
  static void refresh() => changes.value++;

  static DateTime malaysiaTime(DateTime value) =>
      value.toUtc().add(const Duration(hours: 8));

  static String displayTime(DateTime value) {
    final t = malaysiaTime(value);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${t.day.toString().padLeft(2, '0')} ${months[t.month - 1]} ${t.year} · '
        '$hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  Future<CareInboxResult> load({int limit = 100}) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');

    final all = <CareNotice>[];
    final failed = <String>[];

    Future<void> fetch(String source, Future<dynamic> Function() query) async {
      try {
        final result = await query();
        for (final raw in result as List) {
          try {
            all.add(CareNotice.fromRow(source, Map<String, dynamic>.from(raw as Map)));
          } catch (_) {
            debugPrint('[CareInbox] event=invalid_row source=$source');
          }
        }
      } catch (e) {
        failed.add(source);
        debugPrint('[CareInbox] event=load_failed source=$source type=${e.runtimeType}');
      }
    }

    await Future.wait([
      fetch(
        'care',
        () async => await db
            .from('care_notifications')
            .select('id,title,body,type,booking_id,appointment_start,created_at,read_at')
            .eq('user_id', uid)
            .order('created_at', ascending: false)
            .limit(limit),
      ),
      fetch(
        'legacy',
        () async => await db
            .from('notifications')
            .select('notification_id,title,message,type,sos_alert_id,created_at,is_read,read_at,confinement_booking_id,confinement_request_id')
            .eq('user_id', uid)
            .order('created_at', ascending: false)
            .limit(limit),
      ),
      fetch('tele', () async => await db.rpc('care_legacy_tele_inbox', params: {'p_limit': limit})),
      fetch('medication', () async => await db.from('medication_notifications').select().eq('user_id', uid).order('created_at', ascending: false).limit(limit)),
      fetch('symptom', () async => await db.rpc('symptom_pattern_inbox', params: {'p_limit': limit})),
    ]);

    if (db.auth.currentUser?.id != uid) throw StateError('Session changed.');
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return CareInboxResult(all, failed);
  }

  Future<bool> hasUnread() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return false;
    bool failed = false;

    Future<bool> check(Future<dynamic> Function() query) async {
      try {
        return (await query() as List).isNotEmpty;
      } catch (_) {
        failed = true;
        return false;
      }
    }

    final results = await Future.wait([
      check(() async => await db.from('care_notifications').select('id').eq('user_id', uid).isFilter('read_at', null).limit(1)),
      check(() async => await db.from('notifications').select('notification_id').eq('user_id', uid).eq('is_read', false).limit(1)),
      check(() async => await db.from('tele_notifications').select('id').eq('user_id', uid).isFilter('read_at', null).limit(1)),
    ]);

    try { results.add((await db.from('medication_notifications').select('id').eq('user_id',uid).isFilter('read_at',null).limit(1)).isNotEmpty); } catch (_) {}
    try {
      results.add(await db.rpc('symptom_pattern_has_unread') == true);
    } catch (_) {
      // Existing notification sources remain usable if the migration is absent.
    }
    if (db.auth.currentUser?.id != uid) return false;
    if (!results.contains(true) && failed) throw StateError('Unread status unavailable.');
    return results.contains(true);
  }

  Future<void> markRead(CareNotice notice) async {
    if (notice.read) return;
    if (notice.source == 'medication') {
      await db.from('medication_notifications').update({'read_at':DateTime.now().toUtc().toIso8601String()}).eq('id',notice.id).eq('user_id',db.auth.currentUser!.id);
    } else if (notice.source == 'symptom') {
      await db.rpc('symptom_pattern_mark_read', params: {'p_id': notice.id});
    } else {
      await db.rpc('care_mark_read', params: {'p_source': notice.source, 'p_id': notice.id});
    }
    refresh();
  }

  Future<void> markAll() async {
    await db.rpc('care_mark_all_read');
    await db.rpc('symptom_pattern_mark_read');
    await db.from('medication_notifications').update({'read_at':DateTime.now().toUtc().toIso8601String()}).eq('user_id',db.auth.currentUser!.id).isFilter('read_at',null);
    refresh();
  }

  Future<CareNotice?> byId(String id) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await db
        .from('care_notifications')
        .select('id,title,body,type,booking_id,appointment_start,created_at,read_at')
        .eq('user_id', uid)
        .eq('id', id)
        .maybeSingle();
    if (db.auth.currentUser?.id != uid || row == null) return null;
    return CareNotice.fromRow('care', row);
  }
}
