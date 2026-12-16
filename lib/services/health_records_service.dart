import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/health_record_model.dart';

class HealthRecordsService {
  HealthRecordsService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  static const bucket = 'health-records';

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please log in again.');
    return id;
  }

  void _log(String event) {
    if (kDebugMode) {
      debugPrint('[MomEase][HealthRecords][Service] $event');
    }
  }

  Future<List<HealthRecord>> list({String? patientId}) async {
    _log('List started');
    final rows = (await _client.rpc('unified_health_records', params: {'p_patient': patientId ?? _uid})) as List;
    _log('List completed | count=${rows.length}');
    return rows.map((r) => HealthRecord.fromJson(Map<String,dynamic>.from(r as Map))).toList();
  }

  Future<void> upload({
    required String title,
    required String recordType,
    required String fileName,
    required Uint8List bytes,
    String? notes,
    DateTime? checkupDate,
    String? patientId, int? appointmentId,
  }) async {
    final uid = _uid;
    final id = _newUuid();
    final ext = fileName.split('.').last.toLowerCase();
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => throw ArgumentError('Unsupported file type'),
    };
    final owner = patientId ?? uid;
    if (owner != uid && appointmentId == null) throw StateError('Select an appointment.');
    final path = owner == uid ? '$uid/$id.$ext' : '$owner/$uid/$appointmentId/$id.$ext';
    var uploaded = false;
    var stage = 'storage upload';

    _log('Upload started | mime=$mime');
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
      uploaded = true;
      _log('Storage upload completed');

      stage = 'database insert';
      await _client.from('health_records').insert({
        'id': id,
        'user_id': owner,
        'uploaded_by': uid,
        'uploaded_by_role': owner == uid ? 'pregnant_woman' : 'doctor',
        'appointment_id': appointmentId,
        'title': title.trim(),
        'record_type': recordType,
        'notes': (notes ?? '').trim().isEmpty ? null : notes!.trim(),
        'checkup_date': checkupDate == null ? null : _dateOnly(checkupDate),
        'file_path': path,
        'file_name': fileName,
        'file_size': bytes.length,
      });
      _log('Metadata saved');
    } catch (error) {
      _log('Upload failed at $stage | type=${error.runtimeType}');
      if (error is StorageException) {
        _log('Storage status=${error.statusCode} | code=${error.error}');
      } else if (error is PostgrestException) {
        _log('Database code=${error.code ?? 'unknown'}');
      }

      if (uploaded) {
        try {
          await _client.storage.from(bucket).remove([path]);
          _log('Orphan cleanup completed');
        } catch (cleanupError) {
          _log('Orphan cleanup failed | type=${cleanupError.runtimeType}');
        }
      }
      rethrow;
    }
  }

  Future<void> update({
    required HealthRecord record,
    required String title,
    required String recordType,
    String? notes,
    DateTime? checkupDate,
  }) async {
    final uid = _uid;
    if (record.uploadedBy != uid || (record.doctorUploaded && record.storageBucket != bucket)) throw StateError('Access denied.');
    _log('Update started');
    await _client
        .from('health_records')
        .update({
          'title': title.trim(),
          'record_type': recordType,
          'notes': (notes ?? '').trim().isEmpty ? null : notes!.trim(),
          'checkup_date': checkupDate == null ? null : _dateOnly(checkupDate),
        })
        .eq('id', record.id)
        .eq('uploaded_by', uid)
        .select('id')
        .single();
    _log('Update completed');
  }

  Future<String> signedUrl(HealthRecord record) async {
    _log('Preview URL requested');
    return _client.storage.from(record.storageBucket).createSignedUrl(record.filePath, 120);
  }

  Future<void> delete(HealthRecord record) async {
    if (record.userId != _uid || record.doctorUploaded || record.storageBucket != bucket) throw StateError('Access denied.');
    _log('Delete started');
    // Metadata deletion and Storage deletion are not atomic.
    await _client
        .from('health_records')
        .delete()
        .eq('id', record.id)
        .eq('user_id', _uid).select('id').single();
    _log('Metadata deleted');
    await _client.storage.from(bucket).remove([record.filePath]);
    _log('Storage delete completed');
  }

  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _newUuid() {
    final random = Random.secure();
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-'
        '${h.substring(20)}';
  }
}
