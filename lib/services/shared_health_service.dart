import 'iot_risk_assessment_service.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Read-only access to the linked mother's wearable measurements.
/// Database RLS must independently enforce the same active-link restriction.
class SharedHealthSnapshot {
  final String? riskLevel;
  final DateTime? riskAssessedAt;
  final bool accessGranted;
  final String? motherId;
  final String? caregiverName;
  final String? motherName;
  final double? heartRate;
  final double? sleepMinutes;
  final double? steps;
  final DateTime? heartMeasuredAt;
  final DateTime? sleepMeasuredAt;
  final DateTime? stepsMeasuredAt;

  const SharedHealthSnapshot({
    this.riskLevel,
    this.riskAssessedAt,
    this.accessGranted = false,
    this.motherId,
    this.caregiverName,
    this.motherName,
    this.heartRate,
    this.sleepMinutes,
    this.steps,
    this.heartMeasuredAt,
    this.sleepMeasuredAt,
    this.stepsMeasuredAt,
  });
}

class SharedHealthService {
  SharedHealthService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  static const _types = {'heart_rate', 'sleep', 'steps'};

  Future<SharedHealthSnapshot> load() async {
    final session = _client.auth.currentSession;
    final caregiverId = _client.auth.currentUser?.id;
    if (session == null || session.isExpired || caregiverId == null || caregiverId.isEmpty) {
      debugPrint('[SharedHealth] event=load_skipped reason=unauthenticated');
      throw StateError('Sign in to view shared health data.');
    }

    final ownAccount = await _client.from('user_accounts')
        .select('full_name').eq('user_id', caregiverId).maybeSingle();
    final caregiverName = _validName(ownAccount?['full_name']);

    // A caregiver may access only the pregnant woman associated with an active link.
    final links = await _client
        .from('caregiver_links')
        .select('pregnant_user_id,permission_granted')
        .eq('caregiver_user_id', caregiverId)
        .eq('link_status', 'active')
        .limit(2);
    if (links.isEmpty) {
      debugPrint('[SharedHealth] event=link_unavailable');
      return SharedHealthSnapshot(caregiverName: caregiverName);
    }
    if (links.length != 1) {
      debugPrint('[SharedHealth] event=invalid_link_count');
      throw StateError('Unable to determine the linked family member.');
    }
    final motherId = links.first['pregnant_user_id'];
    if (motherId is! String || !_isUuid(motherId)) {
      debugPrint('[SharedHealth] event=invalid_link_identifier');
      throw const FormatException('Invalid linked account.');
    }

    // The caregiver cannot directly SELECT the mother's user_accounts row.
    // This RPC returns only the name for an active, verified caregiver link.
    final motherNameResult = await _client.rpc('get_linked_mother_name');
    final motherName = _validName(motherNameResult);

    if (links.first['permission_granted'] != true ||
        await _client.rpc('can_view_shared_health', params: {'p_pregnant_user_id': motherId}) != true) {
      return SharedHealthSnapshot(motherId: motherId, caregiverName: caregiverName, motherName: motherName);
    }
    // Keep the history query bounded; the last sleep can be several days old.
    final since = DateTime.now().toUtc().subtract(const Duration(days: 8));
    // Query each metric separately so frequent heart-rate rows cannot hide sleep/steps.
    final batches = await Future.wait(_types.map((type) async => await _client
        .from('health_metric_history')
        .select('metric_type,metric_value,unit,measured_at,source')
        .eq('user_id', motherId)
        .eq('source', 'samsung_health')
        .eq('metric_type', type)
        .gte('measured_at', since.toIso8601String())
        .order('measured_at', ascending: false)
        .limit(50)));
    final rows = batches.expand((batch) => batch);
    final risk = await _client.from('iot_risk_assessments')
        .select('risk_level,assessed_at').eq('mother_user_id', motherId).maybeSingle();
    final rawLevel = risk?['risk_level'];
    final assessedAt = DateTime.tryParse(risk?['assessed_at']?.toString() ?? '')?.toLocal();
    final validRisk = rawLevel is String && IotRiskAssessmentService.levels.contains(rawLevel) && assessedAt != null;
    // Recheck after reads, in case consent changed during the request.
    if (_client.auth.currentUser?.id != caregiverId ||
        await _client.rpc('can_view_shared_health', params: {'p_pregnant_user_id': motherId}) != true) {
      return SharedHealthSnapshot(caregiverName: caregiverName, motherName: motherName, motherId: motherId);
    }

    final values = <String, double>{};
    final times = <String, DateTime>{};
    final today = DateTime.now();
    for (final row in rows) {
      final type = row['metric_type'];
      final rawValue = row['metric_value'];
      final rawTime = row['measured_at'];
      if (type is! String || !_types.contains(type) ||
          rawValue is! num || !rawValue.toDouble().isFinite || rawValue < 0 ||
          rawTime is! String) {
        continue;
      }
      final timestamp = DateTime.tryParse(rawTime)?.toLocal();
      if (timestamp == null || timestamp.isAfter(today.add(const Duration(minutes: 5)))) continue;
      final unit = row['unit'];
      if ((type == 'heart_rate' && (unit != 'bpm' || rawValue <= 0 || rawValue > 300)) ||
          (type == 'sleep' && (unit != 'minutes' || rawValue > 1440)) ||
          (type == 'steps' && (unit != 'steps' || rawValue > 200000))) {
        continue;
      }
      // Steps are daily totals, not a rolling all-time count.
      if (type == 'steps' &&
          (timestamp.year != today.year || timestamp.month != today.month || timestamp.day != today.day)) {
        continue;
      }
      if (values.containsKey(type)) continue;
      values[type] = rawValue.toDouble();
      times[type] = timestamp;
      if (values.length == 3) break;
    }
    debugPrint('[SharedHealth] event=load_success metrics=${values.length}');
    return SharedHealthSnapshot(
      accessGranted: true,
      riskLevel: validRisk ? rawLevel : null,
      riskAssessedAt: validRisk ? assessedAt : null,
      motherId: motherId,
      caregiverName: caregiverName,
      motherName: motherName,
      heartRate: values['heart_rate'],
      sleepMinutes: values['sleep'],
      steps: values['steps'],
      heartMeasuredAt: times['heart_rate'],
      sleepMeasuredAt: times['sleep'],
      stepsMeasuredAt: times['steps'],
    );
  }

  String? _validName(Object? raw) {
    if (raw is! String) return null;
    final name = raw.trim();
    if (name.isEmpty || name.length > 150) return null;
    return name;
  }

  bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);
}
