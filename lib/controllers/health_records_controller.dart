import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/health_record_model.dart';
import '../services/health_records_service.dart';

class HealthRecordsController extends ChangeNotifier {
  HealthRecordsController({HealthRecordsService? service, this.patientId, this.appointmentId, this.appointmentDate})
    : _service = service ?? HealthRecordsService();

  final HealthRecordsService _service;
  final String? patientId;
  final int? appointmentId;
  final DateTime? appointmentDate;
  List<HealthRecord> records = [];
  bool loading = false;
  bool busy = false;
  String? loadError;
  bool _disposed=false;
  @override void notifyListeners(){if(!_disposed)super.notifyListeners();}
  @override void dispose(){_disposed=true;super.dispose();}

  void _log(String event) {
    if (kDebugMode) {
      debugPrint('[MomEase][HealthRecords][Controller] $event');
    }
  }

  // Avoid logging raw exception messages: they may contain private file paths,
  // medical metadata, request URLs, or authentication details.
  void _logFailure(String operation, Object error) {
    if (!kDebugMode) return;
    _log('$operation failed: ${error.runtimeType}');
    if (error is StorageException) {
      _log('$operation storage status: ${error.statusCode ?? 'unknown'}');
      _log('$operation storage error code: ${error.error ?? 'unknown'}');
    } else if (error is PostgrestException) {
      _log('$operation database error code: ${error.code ?? 'unknown'}');
    } else if (error is AuthException) {
      _log('$operation auth status: ${error.statusCode ?? 'unknown'}');
    }
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      records = await _service.list(patientId: patientId);
      _log('Records loaded');
    } catch (error) {
      records = [];
      loadError = 'Unable to load health records. Please retry.';
      _logFailure('Load', error);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<String?> upload({
    required String title,
    required String recordType,
    required String fileName,
    required Uint8List bytes,
    String? notes,
    DateTime? checkupDate,
  }) async {
    if (busy) return 'Upload already in progress.';

    final validationError =
        HealthRecordValidator.title(title) ??
        HealthRecordValidator.notes(notes) ??
        HealthRecordValidator.date(checkupDate) ??
        (!HealthRecordValidator.types.contains(recordType)
            ? 'Please select a record type.'
            : null) ??
        HealthRecordValidator.file(fileName, bytes);

    if (validationError != null) {
      _log('Validation failed');
      return validationError;
    }

    _log('Validation passed');
    busy = true;
    notifyListeners();
    try {
      _log('Upload started');
      await _service.upload(
        title: title,
        recordType: recordType,
        fileName: fileName,
        bytes: bytes,
        notes: notes,
        checkupDate: checkupDate,
        patientId: patientId, appointmentId: appointmentId,
      );
      _log('Upload completed');
      return null;
    } catch (error) {
      _logFailure('Upload', error);
      return 'Unable to save your health record. Please try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<String?> update({
    required HealthRecord record,
    required String title,
    required String recordType,
    String? notes,
    DateTime? checkupDate,
  }) async {
    if (busy) return 'Please wait for the current operation.';

    final validationError =
        HealthRecordValidator.title(title) ??
        HealthRecordValidator.notes(notes) ??
        HealthRecordValidator.date(checkupDate) ??
        (!HealthRecordValidator.types.contains(recordType)
            ? 'Please select a record type.'
            : null);
    if (validationError != null) {
      _log('Update validation failed');
      return validationError;
    }

    busy = true;
    notifyListeners();
    try {
      _log('Update started');
      await _service.update(
        record: record,
        title: title,
        recordType: recordType,
        notes: notes,
        checkupDate: checkupDate,
      );
      _log('Update completed');
      return null;
    } catch (error) {
      _logFailure('Update', error);
      return 'Unable to update your health record. Please try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<String> preview(HealthRecord record) => _service.signedUrl(record);

  Future<String?> delete(HealthRecord record) async {
    if (busy) return 'Please wait for the current operation.';
    busy = true;
    notifyListeners();
    try {
      await _service.delete(record);
      records.removeWhere((r) => r.id == record.id);
      _log('Delete completed');
      return null;
    } catch (error) {
      _logFailure('Delete', error);
      return 'Unable to fully delete this record. Please refresh and try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}

class HealthRecordValidator {
  static const int maxBytes = 10 * 1024 * 1024;
  static const types = ['Ultrasound', 'Blood Test', 'Medical Report', 'Other'];

  static String? title(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Please enter a record title.';
    if (v.runes.length < 3 || v.runes.length > 60) {
      return 'Title must be 3–60 characters.';
    }
    return null;
  }

  static String? notes(String? value) => (value ?? '').runes.length > 300
      ? 'Notes cannot exceed 300 characters.'
      : null;

  static String? date(DateTime? value) {
    if (value == null) return null;
    final today = DateTime.now();
    if (DateTime(
      value.year,
      value.month,
      value.day,
    ).isAfter(DateTime(today.year, today.month, today.day))) {
      return 'Date cannot be in the future.';
    }
    return null;
  }

  static String? file(String name, Uint8List bytes) {
    if (bytes.isEmpty) return 'File is empty.';
    if (bytes.length > maxBytes) return 'File size must not exceed 10 MB.';
    final ext = name.split('.').last.toLowerCase();
    if (!['pdf', 'jpg', 'jpeg', 'png'].contains(ext)) {
      return 'Select a PDF, JPG or PNG file.';
    }
    bool valid = false;
    if (ext == 'pdf') {
      valid =
          bytes.length >= 5 && String.fromCharCodes(bytes.take(5)) == '%PDF-';
    }
    if (ext == 'png') {
      valid =
          bytes.length >= 8 &&
          _starts(bytes, [137, 80, 78, 71, 13, 10, 26, 10]);
    }
    if (ext == 'jpg' || ext == 'jpeg') {
      valid =
          bytes.length >= 4 &&
          _starts(bytes, [255, 216, 255]) &&
          bytes[bytes.length - 2] == 255 &&
          bytes.last == 217;
    }
    return valid ? null : 'Invalid or corrupted file.';
  }

  static bool _starts(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }
}
