import '../pregnant_woman/medication_reminder_screen.dart';
import '../pink_book/pink_book_screen.dart';
import '../../widgets/premium_gate.dart';
import '../../services/iot_risk_assessment_service.dart';
import '../../services/iot_trained_model.dart';
import '../confinement/pregnant_confinement_screen.dart';
import '../../widgets/care_notification_bell.dart';
import '../../services/pregnancy_care_service.dart';
import '../../controllers/physical_consultation_controller.dart';
import '../physical_consultation/physical_consultation_screen.dart';
import '../../services/care_notification_service.dart';
import '../pregnant_woman/pregnancy_care_screen.dart';
import '../teleconsultation/teleconsultation_screen.dart';
import '../../widgets/chat_unread_dot.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/education_post_links.dart';
import '../../models/education_model.dart';
import '../pregnant_woman/education_detail_screen.dart';
import '../../widgets/snackbar.dart';

import '../pregnant_woman/pregnant_profile_screen.dart';
import '../pregnant_woman/explore_screen.dart';

import '../pregnant_woman/sos_emergency.dart';

import '../pregnant_woman/chat_room.dart' as pregnant_chat;
import '../pregnant_woman/symptoms_screen.dart';
import '../pregnant_woman/record_mood_dialog.dart';
import '../pregnant_woman/clinical_risk_assessment_screen.dart';
import '../pregnant_woman/my_health_trend_report_screen.dart';

class PregnantHomeScreen extends StatefulWidget {
  const PregnantHomeScreen({super.key});

  @override
  State<PregnantHomeScreen> createState() => _PregnantHomeScreenState();
}

class _PregnantHomeScreenState extends State<PregnantHomeScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _samsungHealth = MethodChannel(
    'com.example.momease/samsung_health',
  );
  static const Duration _healthRefreshInterval = Duration(seconds: 60);
  Timer? _healthVisibilityTimer;
  AppLifecycleState _healthAppState = AppLifecycleState.resumed;
  bool _healthWasVisible = false;
  bool _healthReading = false;
  bool _premiumHealth = false;
  bool _premiumChecking = false;
  bool _historySyncStarted = false;
  bool _openingCopiedPost = false;
  DateTime? _lastHealthAttempt;
  String _homeHeartRate = '--';
  String _homeSleep = '--';
  String _homeSteps = '--';
  DateTime? _heartMeasuredAt;
  DateTime? _sleepStartedAt;
  DateTime? _sleepEndedAt;
  DateTime? _heartLastRead;
  DateTime? _stepsLastRead;
  DateTime? _sleepLastRead;
  String? _healthError;

  // Experimental trained-model screening result; updated during health refresh.
  // The six-feature clinical ML model is not used for these watch readings.
  String? _assessedRiskLevel;
  DateTime? _riskAssessedAt;
  bool _riskSyncFailed = false;
  int? _completeDaySteps;
  DateTime? _completeDayReadAt;

  // Requires native confirmation of a complete previous-day total.
  Future<void> _readCompleteDaySteps() async {
    _completeDaySteps = null;
    _completeDayReadAt = null;
    try {
      final raw = await _samsungHealth.invokeMethod<dynamic>('getYesterdaySteps').timeout(const Duration(seconds: 20));
      if (!mounted || raw is! Map || raw['complete'] != true) return;
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final date = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      final v = raw['steps'];
      if (raw['date'] != date || v is! num || !v.isFinite || v < 0 || v > 100000 || v != v.round()) return;
      _completeDaySteps = v.toInt();
      _completeDayReadAt = now;
    } catch (e) {
      debugPrint('[IoTPrototype] Full-day step reading unavailable: ${e.runtimeType}');
    }
  }

  Future<void> _autoScreen(String userId) async {
    if (!mounted || Supabase.instance.client.auth.currentUser?.id != userId) return;
    bool recent(DateTime? t, Duration limit) => t != null && !DateTime.now().difference(t).isNegative && DateTime.now().difference(t) <= limit;
    final m = RegExp(r'^(\d+)h\s+(\d+)m$').firstMatch(_homeSleep);
    final sleep = m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
    final flags = IotTrainedModel.predict(
      recent(_heartMeasuredAt, const Duration(hours: 1)) ? double.tryParse(_homeHeartRate) : null,
      recent(_sleepEndedAt, const Duration(hours: 48)) ? sleep : null,
      recent(_completeDayReadAt, const Duration(minutes: 2)) ? _completeDaySteps : null,
    );
    final level = IotTrainedModel.level(flags);
    final assessedAt = DateTime.now();
    setState(() {
      _assessedRiskLevel = level;
      _riskAssessedAt = assessedAt;
      _riskSyncFailed = false;
    });
    try {
      await IotRiskAssessmentService().save(level, assessedAt, userId);
    } catch (error) {
      debugPrint('[IoTRisk] event=sync_failed type=${error.runtimeType}');
      if (mounted && Supabase.instance.client.auth.currentUser?.id == userId) {
        setState(() => _riskSyncFailed = true);
      }
    }
    // Experimental PMData-trained model: no real caregiver alerts.
  }

  // Manual fallback when a previously dismissed copied-post prompt should
  // not repeat, or Android cannot distinguish a repeated copy reliably.
  Future<void> _openCopiedPost() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    if (_openingCopiedPost) return;
    setState(() => _openingCopiedPost = true);
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final resourceId = EducationPostLinks.resourceIdFromText(data?.text ?? '');
      if (!mounted) return;
      if (resourceId == null) {
        MomEaseSnackBar.showInfo(
          context,
          message: 'Copy a MomEase Learn post link first.',
        );
        return;
      }
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null || session.isExpired) {
        MomEaseSnackBar.showInfo(context, message: 'Sign in to view this post.');
        return;
      }
      final row = await Supabase.instance.client
          .from('educational_resources')
          .select()
          .eq('resource_id', resourceId)
          .eq('status', 'published')
          .maybeSingle();
      if (!mounted) return;
      if (row == null) {
        MomEaseSnackBar.showError(context, message: 'This learning post is unavailable.');
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EducationDetailScreen(
            resource: EducationResource.fromJson(row),
          ),
        ),
      );
    } on PlatformException catch (error) {
      debugPrint('[LEARN LINK] Clipboard read failed: ${error.code}');
      if (mounted) {
        MomEaseSnackBar.showError(context, message: 'Unable to read copied post.');
      }
    } catch (error) {
      debugPrint('[LEARN LINK] Manual opening failed: ${error.runtimeType}');
      if (mounted) {
        MomEaseSnackBar.showError(context, message: 'Unable to open learning post.');
      }
    } finally {
      if (mounted) setState(() => _openingCopiedPost = false);
    }
  }

  Widget _buildOpenCopiedPostAction() => Material(
    color: const Color(0xFFFFEDF6),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _openingCopiedPost ? null : _openCopiedPost,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.link_rounded, color: Color(0xFFD91C78), size: 21),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Open copied post',
                style: TextStyle(
                  color: Color(0xFF19264B),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            if (_openingCopiedPost)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFD91C78), size: 21),
          ],
        ),
      ),
    ),
  );

  Future<void> _openClinicalAssessment() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    await Navigator.of(context).push<ClinicalRiskAssessmentResult>(
      MaterialPageRoute(
        builder: (_) => ClinicalRiskAssessmentScreen(
          heartRate: double.tryParse(_homeHeartRate),
          sleepDuration: _homeSleep,
          steps: _completeDaySteps,
          heartMeasuredAt: _heartMeasuredAt,
          sleepEndedAt: _sleepEndedAt,
          stepsReadAt: _completeDayReadAt,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshHomeHealth();
  }


  String _formatHealthTime(DateTime? time) {
    if (time == null) return '--';
    final t = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  DateTime? _fromMillis(dynamic value) => value is num
      ? DateTime.fromMillisecondsSinceEpoch(value.toInt()).toLocal()
      : null;

  @override
  void initState() {
    super.initState();
    _loadCareOverview();
    WidgetsBinding.instance.addObserver(this);
    _healthVisibilityTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkHomeHealthVisibility(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkHomeHealthVisibility();

      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _healthAppState = state;
    if (state == AppLifecycleState.resumed) {
      _checkHomeHealthVisibility();
      _loadCareOverview();
    } else {
      _healthWasVisible = false;
    }
  }

  bool get _isHomeVisible {
    if (!mounted || _healthAppState != AppLifecycleState.resumed) return false;
    final route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  void _checkHomeHealthVisibility() {
    if (!mounted) return;
    if (!_isHomeVisible) {
      _healthWasVisible = false;
      return;
    }
    final now = DateTime.now();
    final justBecameVisible = !_healthWasVisible;
    _healthWasVisible = true;
    if (justBecameVisible) _loadCareOverview();
    if (justBecameVisible ||
        _lastHealthAttempt == null ||
        now.difference(_lastHealthAttempt!) >= _healthRefreshInterval) {
      _refreshHomeHealth();
    }
  }

  Future<void> _refreshHomeHealth() async {
    if (!mounted || !_isHomeVisible || _healthReading || _premiumChecking) return;
    _premiumChecking = true;
    _lastHealthAttempt = DateTime.now();
    final allowed = await PremiumGate.allowed();
    _premiumChecking = false;
    if (!mounted) return;
    setState(() {
      _premiumHealth = allowed;
      if (!allowed) {
        _homeHeartRate = '--'; _homeSleep = '--'; _homeSteps = '--';
        _assessedRiskLevel = null; _riskAssessedAt = null;
      }
    });
    if (!allowed || !_isHomeVisible) return;
    unawaited(_syncSamsungHistory());
    setState(() {
      _healthReading = true;
      _healthError = null;
    });
    _lastHealthAttempt = DateTime.now();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    try {
      await Future.wait<void>([
        _readHomeHeartRate(),
        _readHomeSteps(),
        _readHomeSleep(),
        _readCompleteDaySteps(),
      ]);
      if (userId != null) await _autoScreen(userId);
    } finally {
      if (mounted) setState(() => _healthReading = false);
    }
  }

  // One bounded history backfill per screen lifetime. 7 local calendar days.
  // Keep daily live refresh separate, so history failures do not block the UI.
  Future<void> _syncSamsungHistory() async {
    if (_historySyncStarted) return;
    _historySyncStarted = true;
    try {
      final raw = await _samsungHealth.invokeMethod<List<dynamic>>(
        'getHealthHistory',
        <String, dynamic>{'days': 7},
      );
      if (raw == null) return;
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;
      final unique = <String, Map<String, dynamic>>{};
      for (final item in raw) {
        if (item is! Map) continue;
        final type = item['type'];
        final value = item['value'];
        final measured = _fromMillis(item['timestamp']);
        if (type is! String || value is! num || measured == null ||
            !value.toDouble().isFinite || value < 0) {
          continue;
        }
        final unit = switch (type) {
          'heart_rate' => 'bpm',
          'sleep' => 'minutes',
          'steps' => 'steps',
          _ => null,
        };
        if (unit == null) continue;
        final iso = measured.toUtc().toIso8601String();
        unique['$type|$iso'] = <String, dynamic>{
          'user_id': userId,
          'metric_type': type,
          'metric_value': value.toDouble(),
          'unit': unit,
          'measured_at': iso,
          'source': 'samsung_health',
        };
      }
      final records = unique.values.toList();
      const batchSize = 100;
      for (var i = 0; i < records.length; i += batchSize) {
        final end = (i + batchSize < records.length)
            ? i + batchSize
            : records.length;
        await Supabase.instance.client.from('health_metric_history').upsert(
          records.sublist(i, end),
          onConflict: 'user_id,metric_type,measured_at,source',
        );
      }
      debugPrint('[HealthHistory] Historical sync saved ${records.length} records');
    } on PlatformException catch (error) {
      debugPrint('[HealthHistory] Native sync failed: ${error.code}');
    } catch (error) {
      debugPrint('[HealthHistory] Sync failed: ${error.runtimeType}');
    }
  }

  // Persist real wearable measurements without blocking the dashboard UI.
  // A stable measured_at prevents duplicate rows on periodic refreshes.
  Future<void> _saveWearableMetric({
    required String type,
    required double value,
    required String unit,
    required DateTime measuredAt,
  }) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      debugPrint('[HealthHistory] Skipped $type: user not authenticated');
      return;
    }
    try {
      await client.from('health_metric_history').upsert(
        {
          'user_id': userId,
          'metric_type': type,
          'metric_value': value,
          'unit': unit,
          'measured_at': measuredAt.toUtc().toIso8601String(),
          'source': 'samsung_health',
        },
        onConflict: 'user_id,metric_type,measured_at,source',
      );
      debugPrint('[HealthHistory] Saved $type');
    } catch (error) {
      // Do not print private health measurements or authentication details.
      debugPrint('[HealthHistory] Save failed for $type: ${error.runtimeType}');
      if (mounted) {
        setState(() => _healthError =
            'Health data is displayed but could not be saved. Check connection and permissions.');
      }
    }
  }

  Future<void> _readHomeHeartRate() async {
    try {
      final result = await _samsungHealth.invokeMethod<dynamic>(
        'getLatestHeartRate',
      ).timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final bpm = result is Map ? result['bpm'] : null;
      final measured = result is Map ? _fromMillis(result['timestamp']) : null;
      setState(() {
        _homeHeartRate = bpm is num && bpm > 0 ? bpm.toStringAsFixed(0) : '--';
        _heartMeasuredAt = measured;
        _heartLastRead = DateTime.now();
      });
      if (bpm is num && bpm > 0 && measured != null) {
        await _saveWearableMetric(
          type: 'heart_rate',
          value: bpm.toDouble(),
          unit: 'bpm',
          measuredAt: measured,
        );
      }
    } catch (error) {
      debugPrint('[PregnantHome] Samsung heart rate: $error');
      if (mounted) {
        setState(
          () =>
              _healthError = 'Some Samsung Health data could not be refreshed.',
        );
      }
      // Preserve the last successfully retrieved reading on transient failures.
    }
  }

  Future<void> _readHomeSteps() async {
    try {
      final result = await _samsungHealth.invokeMethod<dynamic>(
        'getTodaySteps',
      ).timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() {
        _homeSteps = result is num && result >= 0
            ? result.toInt().toString()
            : '--';
        _stepsLastRead = DateTime.now();
      });
      if (result is num && result >= 0) {
        final now = DateTime.now();
        // Steps are a cumulative daily total: update one row per local day.
        final localDay = DateTime(now.year, now.month, now.day);
        await _saveWearableMetric(
          type: 'steps',
          value: result.toDouble(),
          unit: 'steps',
          measuredAt: localDay,
        );
      }
    } catch (error) {
      debugPrint('[PregnantHome] Samsung steps: $error');
      if (mounted) {
        setState(
          () =>
              _healthError = 'Some Samsung Health data could not be refreshed.',
        );
      }
    }
  }

  Future<void> _readHomeSleep() async {
    try {
      final result = await _samsungHealth.invokeMethod<dynamic>(
        'getLatestSleep',
      ).timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final minutes = result is Map ? result['durationMinutes'] : null;
      final started = result is Map ? _fromMillis(result['startTime']) : null;
      final ended = result is Map ? _fromMillis(result['endTime']) : null;
      setState(() {
        if (minutes is num && minutes >= 0) {
          final total = minutes.toInt();
          _homeSleep = '${total ~/ 60}h ${total % 60}m';
        } else {
          _homeSleep = '--';
        }
        _sleepStartedAt = started;
        _sleepEndedAt = ended;
        _sleepLastRead = DateTime.now();
      });
      if (minutes is num && minutes >= 0 && ended != null) {
        await _saveWearableMetric(
          type: 'sleep',
          value: minutes.toDouble(),
          unit: 'minutes',
          measuredAt: ended,
        );
      }
    } catch (error) {
      debugPrint('[PregnantHome] Samsung sleep: $error');
      if (mounted) {
        setState(
          () =>
              _healthError = 'Some Samsung Health data could not be refreshed.',
        );
      }
    }
  }

  @override
  void dispose() {
    _healthVisibilityTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  PregnancyCareData? _careData;
  final _careAppointments = PhysicalConsultationController();
  Map<String,dynamic>? _nextAppointment;
  bool _careLoading = true;
  bool _careFetching = false;
  bool _careProfileError = false;
  bool _careAppointmentError = false;
  Future<void> _loadCareOverview() async {
    if (_careFetching || !mounted) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    _careFetching = true;
    PregnancyCareData? data; Map<String,dynamic>? next;
    bool profileError = false, appointmentError = false;
    try { data = await PregnancyCareService().load(); } catch (_) { profileError = true; }
    try {
      final rows = await _careAppointments.combinedAppointments();
      final upcoming = rows.where((r) => r['status'] == 'confirmed' && (DateTime.tryParse(r['start_at']?.toString() ?? '')?.isAfter(DateTime.now()) ?? false)).toList()
        ..sort((a,b) => DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
      if (upcoming.isNotEmpty) next = upcoming.first;
    } catch (_) { appointmentError = true; }
    _careFetching = false;
    if (mounted && Supabase.instance.client.auth.currentUser?.id == uid) {
      setState(() {
      _careData = data; _nextAppointment = next; _careLoading = false; _careProfileError = profileError; _careAppointmentError = appointmentError;
    });
    }
  }
  String get _careWeekLabel => _careLoading ? 'Loading pregnancy stage...' : _careProfileError ? 'Unable to load pregnancy stage' : _careData?.weeksLabel ?? 'Pregnancy stage unavailable';
  Future<void> _openPregnancyCare() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PregnancyCareScreen()));
    if (mounted) await _loadCareOverview();
  }
  Future<void> _openAppointments() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PhysicalConsultationScreen(caregiver: false)));
    if (mounted) await _loadCareOverview();
  }
  Future<void> _openUpcomingAppointments() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const _UpcomingAppointmentsScreen(),
    ));
    if (mounted) await _loadCareOverview();
  }

  Future<void> _openNextAppointment() async {
    final next = _nextAppointment;
    if (next == null) { await _openUpcomingAppointments(); return; }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      next['appointment_type'] == 'Physical Consultation'
        ? PhysicalAppointmentDetailScreen(controller: _careAppointments, row: next, doctor: false, caregiver: false)
        : TeleconsultationDetailScreen(booking: next, role: 'pregnant_woman', onChange: _loadCareOverview)));
    if (mounted) await _loadCareOverview();
  }

  int _selectedIndex = 2;

  // ===============================================================

  // COLORS

  // ===============================================================

  Future<void> _openProfile() async {
    debugPrint('[PregnantHomeScreen] Opening Profile Screen');

    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PregnantProfileScreen()),
    );
    if (mounted) await _loadCareOverview();
  }

  void _openSosEmergency() {
    debugPrint('[PregnantHomeScreen] Opening SOS Emergency Screen');
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SosEmergencyScreen()));
  }

  Future<void> _openChatRoom() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    debugPrint('[PregnantHomeScreen] Opening Chat Room');
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const pregnant_chat.ChatRoom()),
    );
  }

  static const Color _pink = Color(0xFFF52E91);

  static const Color _darkPink = Color(0xFFD91C78);

  static const Color _green = Color(0xFF3BB54A);

  // ===============================================================

  // BUILD

  // ===============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        bottom: false,

        child: LayoutBuilder(
          builder: (context, constraints) {
            final double screenWidth = constraints.maxWidth;

            final double horizontalPadding = (screenWidth * 0.05).clamp(
              16.0,

              22.0,
            );

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),

                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,

                      12,

                      horizontalPadding,

                      18,
                    ),

                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            _buildHeader(),

                            const SizedBox(height: 13),

                            _buildDivider(),

                            const SizedBox(height: 13),

                            _buildSectionTitle('Pregnancy Overview'),

                            const SizedBox(height: 8),

                            _buildPregnancyOverview(),

                            const SizedBox(height: 12),
                            _buildSectionTitle('Quick Access'),
                            const SizedBox(height: 8),
                            _buildQuickAccess(),
                            const SizedBox(height: 10),
                            _buildPinkBookEntry(),
                            const SizedBox(height: 10),
                            _buildConfinementEntry(),
                            const SizedBox(height: 14),
                            _buildUpcomingHeader(),
                            const SizedBox(height: 8),
                            _buildUpcomingCare(),
                            const SizedBox(height: 16),
                            _buildSectionTitle('Health Overview'),
                            const SizedBox(height: 8),
                            if (_premiumHealth) ...[
                              _buildHealthOverview(),
                              const SizedBox(height: 10),
                              _buildHealthRefreshPanel(),
                            ] else
                              OutlinedButton.icon(onPressed: () async {
                                if (await PremiumGate.require(context) && mounted) await _refreshHomeHealth();
                              }, icon: const Icon(Icons.lock_outline), label: const Text('Unlock Health Monitoring')),
                            const SizedBox(height: 12),

                            _buildOpenCopiedPostAction(),

                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                _buildBottomNavigation(),
              ],
            );
          },
        ),
      ),
    );
  }

  // ===============================================================

  // HEADER

  // ===============================================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'Good Morning, Mama',

                style: TextStyle(
                  color: Color(0xFF171717),

                  fontSize: 20,

                  fontWeight: FontWeight.w800,

                  height: 1.05,
                ),
              ),

              SizedBox(height: 4),

              Text(
                _careWeekLabel,

                style: TextStyle(
                  color: Color(0xFF6F6A72),

                  fontSize: 10.5,

                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 10),

        _buildNotificationButton(),

        const SizedBox(width: 13),

        _buildProfileButton(),
      ],
    );
  }

  Widget _buildNotificationButton() => const CareNotificationBell(color: _darkPink);

  Widget _buildProfileButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(50),

      onTap: _openProfile,

      child: Container(
        width: 34,

        height: 34,

        decoration: const BoxDecoration(
          shape: BoxShape.circle,

          color: _darkPink,
        ),

        child: const Icon(Icons.person_rounded, color: Colors.white, size: 19),
      ),
    );
  }

  Widget _buildDivider() {
    return Container(height: 1, color: const Color(0xFFF0EDF0));
  }

  // ===============================================================

  // SECTION TITLE

  // ===============================================================

  Widget _buildSectionTitle(String title) {
    return Text(
      title,

      style: const TextStyle(
        color: Color(0xFF282228),

        fontSize: 15.5,

        fontWeight: FontWeight.w800,

        height: 1.1,
      ),
    );
  }

  // ===============================================================

  // PREGNANCY OVERVIEW

  // ===============================================================

  Widget _buildPregnancyOverview() {
    final progress = _careData?.progress;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7D9EC), Color(0xFFF5CDE6)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.pregnant_woman_rounded, color: _darkPink, size: 24),
              const SizedBox(width: 6),
              Expanded(child: Text(_careWeekLabel, style: const TextStyle(
                color: Color(0xFF352631), fontSize: 14, fontWeight: FontWeight.w800))),
              const SizedBox(width: 6),
              Text(progress == null ? '--' : '${(progress * 100).round()}%',
                style: const TextStyle(color: Color(0xFF765D6D), fontSize: 11,
                  fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: (progress ?? 0.0).clamp(0.0, 1.0).toDouble(),
              backgroundColor: Colors.white,
              valueColor: const AlwaysStoppedAnimation<Color>(_darkPink),
            ),
          ),
          const SizedBox(height: 7),
          Text('Expected delivery: ${PregnancyCareData.dateLabel(_careData?.due)}',
            style: const TextStyle(color: Color(0xFF352631), fontSize: 11,
              fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _openPregnancyCare,
                style: TextButton.styleFrom(foregroundColor: _darkPink,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 36)),
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: const Text('Pregnancy Calendar', style: TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w700)),
              ),
              _buildTrendReportButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPinkBookEntry() => _buildCareEntry(title:'My Pink Book',subtitle:'Antenatal records, trends and reports',icon:Icons.menu_book_rounded,onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PinkBookScreen())));
  Widget _buildConfinementEntry() => _buildCareEntry(title:'Confinement Centres',subtitle:'Browse centres and book your stay',icon:Icons.bed_outlined,onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PregnantConfinementScreen())));

  Widget _buildCareEntry({required String title, required String subtitle, required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: const Color(0xFFFFF0F6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Icon(icon, color: _darkPink, size: 23),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w700, color: Color(0xFF17214A))),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(
                  fontSize: 11, color: Color(0xFF6F6A72))),
              ],
            )),
            const Icon(Icons.chevron_right_rounded, color: _darkPink, size: 20),
          ]),
        ),
      ),
    );
  }

  Widget _buildTrendReportButton() {
    return Material(
      color: Colors.white.withValues(alpha: 0.62),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () async {
          if (!await PremiumGate.require(context) || !mounted) return;
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MyHealthTrendReportScreen()));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insert_chart_outlined_rounded,
                  size: 16, color: _darkPink),
              const SizedBox(width: 5),
              Text('Report',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _darkPink,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  // ===============================================================

  // HEALTH OVERVIEW

  // ===============================================================

  Widget _buildHealthRefreshPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _healthReading ? null : _refreshHomeHealth,
            icon: Icon(
              _healthReading
                  ? Icons.hourglass_top_rounded
                  : Icons.refresh_rounded,
              size: 18,
            ),
            label: Text(
              _healthReading
                  ? 'Refreshing health data...'
                  : 'Refresh Health Data',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _darkPink,
              side: const BorderSide(color: _darkPink),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        if (_healthError != null) ...[
          const SizedBox(height: 4),
          Text(
            _healthError!,
            style: const TextStyle(fontSize: 10, color: Colors.deepOrange),
          ),
        ],
      ],
    );
  }

  Widget _buildHealthOverview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const double gap = 9;

        final double cardWidth = (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,

          runSpacing: 9,

          children: [
            SizedBox(
              width: cardWidth,

              child: _buildHealthCard(
                icon: Icons.favorite_border_rounded,

                iconColor: const Color(0xFFE94492),

                iconBackground: Colors.white,

                background: const LinearGradient(
                  begin: Alignment.topLeft,

                  end: Alignment.bottomRight,

                  colors: [Color(0xFFF4E6FB), Color(0xFFEADDF8)],
                ),

                title: 'Heart Rate',

                value: _homeHeartRate,

                unit: 'bpm',
                detail: _heartMeasuredAt == null
                    ? 'Updated: --'
                    : 'Updated: ${_formatHealthTime(_heartMeasuredAt)}',
              ),
            ),

            SizedBox(
              width: cardWidth,

              child: _buildHealthCard(
                icon: Icons.nightlight_round,

                iconColor: const Color(0xFFE1448F),

                iconBackground: Colors.white,

                background: const LinearGradient(
                  begin: Alignment.topLeft,

                  end: Alignment.bottomRight,

                  colors: [Color(0xFFF2E3FC), Color(0xFFE7D9F6)],
                ),

                title: 'Sleep',

                value: _homeSleep,
                detail: _sleepEndedAt == null
                    ? 'Updated: --'
                    : 'Updated: ${_formatHealthTime(_sleepEndedAt)}',
              ),
            ),

            SizedBox(
              width: cardWidth,

              child: _buildHealthCard(
                icon: Icons.directions_walk_rounded,

                iconColor: const Color(0xFFDE5E92),

                iconBackground: Colors.white,

                background: const LinearGradient(
                  begin: Alignment.topLeft,

                  end: Alignment.bottomRight,

                  colors: [Color(0xFFE8F0FF), Color(0xFFDCE7FA)],
                ),

                title: 'Activity',

                value: _homeSteps,

                unit: 'steps',
                detail: 'Updated: ${_formatHealthTime(_stepsLastRead)}',
              ),
            ),

            SizedBox(width: cardWidth, child: _buildRiskCard()),
          ],
        );
      },
    );
  }

  Widget _buildHealthCard({
    required IconData icon,

    required Color iconColor,

    required Color iconBackground,

    required Gradient background,

    required String title,

    required String value,

    String? unit,
    String? detail,
  }) {
    return Container(
      height: 119,

      padding: const EdgeInsets.fromLTRB(13, 11, 10, 10),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),

        gradient: background,
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 27,

            height: 27,

            decoration: BoxDecoration(
              shape: BoxShape.circle,

              color: iconBackground,
            ),

            child: Icon(icon, color: iconColor, size: 15),
          ),

          const SizedBox(height: 6),

          Text(
            title,

            style: const TextStyle(
              color: Color(0xFF716773),

              fontSize: 9.5,

              fontWeight: FontWeight.w500,
            ),
          ),

          const Spacer(),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,

            children: [
              Flexible(
                child: Text(
                  value,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: Color(0xFF29242B),

                    fontSize: 16,

                    fontWeight: FontWeight.w800,

                    height: 1,
                  ),
                ),
              ),

              if (unit != null) ...[
                const SizedBox(width: 4),

                Padding(
                  padding: const EdgeInsets.only(bottom: 1),

                  child: Text(
                    unit,

                    style: const TextStyle(
                      color: Color(0xFF716773),

                      fontSize: 8.5,

                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8.5, color: Color(0xFF716773)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRiskCard() {
    final risk = _assessedRiskLevel;
    final isAssessed = risk != null;
    final Color riskColor = IotRiskAssessmentService.isStale(_riskAssessedAt) ? const Color(0xFF697786) : switch (risk) {
      'Needs Attention' => const Color(0xFFC17D21),
      'Normal' => const Color(0xFF27845C),
      'Medium Risk' || 'Moderate Risk' => const Color(0xFFC17D21),
      'High Risk' => const Color(0xFFD84A54),
      _ => const Color(0xFF697786),
    };
    final String riskLabel = risk ?? (_healthReading ? 'Checking...' : 'Not assessed');

    return InkWell(
      onTap: _openClinicalAssessment,
      borderRadius: BorderRadius.circular(12),
      child: Container(
      height: 119,
      padding: const EdgeInsets.fromLTRB(13, 11, 10, 10),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE3FAF6), Color(0xFFD4F4F0)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Icon(
              isAssessed
                  ? Icons.health_and_safety_outlined
                  : Icons.help_outline,
              color: riskColor,
              size: 15,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Risk Level',
            style: TextStyle(
              color: Color(0xFF65736E),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: riskColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  risk == 'Normal'
                      ? Icons.check_rounded
                      : Icons.info_outline,
                  size: 9,
                  color: Colors.white,
                ),
                const SizedBox(width: 3),
                Flexible(child: Text(
                  riskLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                )),
              ],
            ),
          ),
          if (risk == 'Insufficient Data')
            const Text('Check recent health readings', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 8, color: Color(0xFF65736E))),
          if (_riskAssessedAt != null) ...[
            const SizedBox(height: 3),
            Text(
              _riskSyncFailed ? 'Not synced' : IotRiskAssessmentService.isStale(_riskAssessedAt) ? 'Outdated: ${_formatHealthTime(_riskAssessedAt)}' : 'Assessed: ${_formatHealthTime(_riskAssessedAt)}',
              style: const TextStyle(fontSize: 8, color: Color(0xFF65736E)),
            ),
          ],
        ],
      ),
      ),
    );
  }

  // ===============================================================

  // UPCOMING CARE

  // ===============================================================

  Widget _buildUpcomingHeader() {
    return Row(
      children: [
        Expanded(child: _buildSectionTitle('Upcoming Care')),

        GestureDetector(
          onTap: _openUpcomingAppointments,

          child: const Text(
            'View All',

            style: TextStyle(
              color: _darkPink,

              fontSize: 9.5,

              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingCare() {
    final start = DateTime.tryParse(_nextAppointment?['start_at']?.toString() ?? '');
    final when = start == null ? null : CareNotificationService.displayTime(start).split(' · ');
    return GestureDetector(onTap: _openNextAppointment, child: Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),

        gradient: const LinearGradient(
          begin: Alignment.centerLeft,

          end: Alignment.centerRight,

          colors: [Color(0xFFFFFCE9), Color(0xFFFFF7D9)],
        ),

        border: Border.all(color: const Color(0xFFF7F0CB)),
      ),

      child: Row(
        children: [
          Container(
            width: 35,

            height: 35,

            decoration: const BoxDecoration(
              color: Colors.white,

              shape: BoxShape.circle,
            ),

            child: const Icon(
              Icons.calendar_month_outlined,

              color: _pink,

              size: 18,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Prenatal Appointment',

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: _darkPink,

                    fontSize: 10.5,

                    fontWeight: FontWeight.w700,
                  ),
                ),

                if (_nextAppointment != null) ...[
                  const SizedBox(height: 2),
                  Text(_nextAppointment!['appointment_type']?.toString() ?? '',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF8065A7), fontSize: 10, fontWeight: FontWeight.w700)),
                ],
                SizedBox(height: 3),

                Text(
                  _careLoading ? 'Loading appointments...' : _careAppointmentError ? 'Unable to load appointments' : _nextAppointment == null ? 'No upcoming appointments' : (_nextAppointment!['doctor_name']?.toString() ?? 'Doctor'),

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: Color(0xFFD75C94),

                    fontSize: 9,

                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,

            children: [
              Text(
                when?.first ?? '—',

                style: TextStyle(
                  color: _darkPink,

                  fontSize: 10,

                  fontWeight: FontWeight.w700,
                ),
              ),

              SizedBox(height: 2),

              Text(
                when?.last ?? '—',

                style: TextStyle(
                  color: _pink,

                  fontSize: 8.5,

                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    ));
  }

  // ===============================================================

  // QUICK ACCESS

  // ===============================================================

  Widget _buildQuickAccess() {
    const List<_QuickAccessItem> items = [
      _QuickAccessItem(
        title: 'Record\nSymptom',

        icon: Icons.edit_note_rounded,

        background: Color(0xFFF1E3FA),

        iconColor: Color(0xFFC648A0),
      ),

      _QuickAccessItem(
        title: 'Record\nMood',

        icon: Icons.sentiment_satisfied_alt_rounded,

        background: Color(0xFFF0E0F9),

        iconColor: Color(0xFFC7469F),
      ),

      _QuickAccessItem(
        title: 'Medication\nReminder',

        icon: Icons.medication_outlined,

        background: Color(0xFFEBDDF7),

        iconColor: Color(0xFFB8429A),
      ),

      _QuickAccessItem(
        title: 'Emergency\nSOS',

        icon: Icons.emergency_rounded,

        background: Color(0xFFF9D6D2),

        iconColor: Color(0xFFE85B50),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const double spacing = 7;

        final double itemWidth = (constraints.maxWidth - (spacing * 3)) / 4;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: List.generate(items.length, (index) {
            final item = items[index];

            return Padding(
              padding: EdgeInsets.only(
                right: index == items.length - 1 ? 0 : spacing,
              ),

              child: SizedBox(
                width: itemWidth,

                child: _buildQuickAccessItem(item),
              ),
            );
          }),
        );
      },
    );
  }

  Future<void> _openRecordMood() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    debugPrint('[PregnantHome] Opening mood recorder');
    final saved = await RecordMoodDialog.show(context);
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your mood has been saved successfully.')),
    );
  }

  Widget _buildQuickAccessItem(_QuickAccessItem item) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),

      onTap: () async {
        if (item.title != 'Emergency\nSOS' && (!await PremiumGate.require(context) || !mounted)) return;
        if (item.title == 'Emergency\nSOS') {
          _openSosEmergency();
        } else if (item.title == 'Record\nSymptom') {
          debugPrint('[PregnantHome] Opening Symptoms.');
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SymptomsScreen()),
          );
        } else if (item.title == 'Record\nMood') {
          _openRecordMood();
        } else if (item.title == 'Medication\nReminder') {
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MedicationReminderScreen()));
        }
      },

      child: Container(
        height: 77,

        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),

        decoration: BoxDecoration(
          color: item.background,

          borderRadius: BorderRadius.circular(12),
        ),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 27,

              height: 27,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: Colors.white.withValues(alpha: 0.9),
              ),

              child: Icon(item.icon, color: item.iconColor, size: 15),
            ),

            const SizedBox(height: 5),

            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,

                child: Text(
                  item.title,

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: Color(0xFF725D75),

                    fontSize: 8.5,

                    fontWeight: FontWeight.w500,

                    height: 1.12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===============================================================

  // BOTTOM NAVIGATION

  // ===============================================================

  Widget _buildBottomNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,

        border: const Border(
          top: BorderSide(color: Color(0xFFF2EFF2), width: 1),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),

            blurRadius: 10,

            offset: const Offset(0, -3),
          ),
        ],
      ),

      child: SafeArea(
        top: false,

        child: SizedBox(
          height: 65,

          child: Row(
            children: [
              Expanded(
                child: _buildNavItem(
                  index: 0,

                  icon: Icons.explore_outlined,

                  label: 'Explore',
                ),
              ),

              Expanded(
                child: _buildNavItem(
                  index: 1,

                  icon: Icons.chat_bubble_outline_rounded,

                  label: 'Chat',
                ),
              ),

              Expanded(child: _buildHomeNavItem()),

              Expanded(
                child: _buildNavItem(
                  index: 3,

                  icon: Icons.calendar_month_outlined,

                  label: 'Appts',
                ),
              ),

              Expanded(
                child: _buildNavItem(
                  index: 4,

                  icon: Icons.person_outline_rounded,

                  label: 'Profile',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,

    required IconData icon,

    required String label,
  }) {
    final bool selected = _selectedIndex == index;

    return InkWell(
      onTap: () async {
        if (index == 0) {
          if (!await PremiumGate.require(context) || !mounted) return;
          debugPrint('[PregnantHomeScreen] Opening Explore Screen');
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ExploreScreen()),
          );
          return;
        }

        if (index == 1) {
          _openChatRoom();
          return;
        }

        if (index == 3) {
          _openAppointments();
          return;
        }

        if (index == 4) {
          _openProfile();

          return;
        }

        debugPrint('[PregnantHomeScreen] Tab not connected: $label');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label page is not available yet.')),
        );
      },

      child: SizedBox(
        height: double.infinity,

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            (index == 1
                ? ChatUnreadDot(
                    child: Icon(
                      icon,
                      size: 19,
                      color: selected ? _darkPink : const Color(0xFF5C505A),
                    ),
                  )
                : Icon(
                    icon,
                    size: 19,
                    color: selected ? _darkPink : const Color(0xFF5C505A),
                  )),

            const SizedBox(height: 3),

            Text(
              label,

              style: TextStyle(
                color: selected ? _darkPink : const Color(0xFF5C505A),

                fontSize: 8.5,

                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeNavItem() {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedIndex = 2;
        });
      },

      child: SizedBox(
        height: double.infinity,

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 51,

              height: 42,

              decoration: BoxDecoration(
                color: _darkPink,

                borderRadius: BorderRadius.circular(10),

                boxShadow: [
                  BoxShadow(
                    color: _darkPink.withValues(alpha: 0.20),

                    blurRadius: 8,

                    offset: const Offset(0, 3),
                  ),
                ],
              ),

              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,

                children: [
                  Icon(Icons.home_rounded, color: Colors.white, size: 19),

                  SizedBox(height: 1),

                  Text(
                    'Home',

                    style: TextStyle(
                      color: Colors.white,

                      fontSize: 8.5,

                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =================================================================

// QUICK ACCESS MODEL

// =================================================================

class _QuickAccessItem {
  final String title;

  final IconData icon;

  final Color background;

  final Color iconColor;

  const _QuickAccessItem({
    required this.title,

    required this.icon,

    required this.background,

    required this.iconColor,
  });
}


/// Read-only overview of the mother's future confirmed appointments.
class _UpcomingAppointmentsScreen extends StatefulWidget {
  const _UpcomingAppointmentsScreen();

  @override
  State<_UpcomingAppointmentsScreen> createState() => _UpcomingAppointmentsScreenState();
}

class _UpcomingAppointmentsScreenState extends State<_UpcomingAppointmentsScreen> {
  final _controller = PhysicalConsultationController();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _fetching = false;
  bool _error = false;
  static const _navy = Color(0xFF17214A);
  static const _pink = Color(0xFFD91C78);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted || _fetching) return;
    _fetching = true;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    setState(() { _loading = true; _error = false; });
    try {
      if (uid == null) throw StateError('Sign in required');
      final rows = await _controller.combinedAppointments();
      if (!mounted) return;
      if (Supabase.instance.client.auth.currentUser?.id != uid) {
        setState(() { _rows = []; _error = true; });
        return;
      }
      final now = DateTime.now();
      final upcoming = rows.where((row) => row['status'] == 'confirmed' &&
        (DateTime.tryParse(row['start_at']?.toString() ?? '')?.isAfter(now) ?? false)).toList()
        ..sort((a, b) => DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
      setState(() => _rows = upcoming);
    } catch (error) {
      debugPrint('[UpcomingAppointments] Load failed: ${error.runtimeType}');
      if (mounted) setState(() { _rows = []; _error = true; });
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Map<String, dynamic> row) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      row['appointment_type'] == 'Physical Consultation'
        ? PhysicalAppointmentDetailScreen(controller: _controller, row: row, doctor: false, caregiver: false)
        : TeleconsultationDetailScreen(booking: row, role: 'pregnant_woman', onChange: _load),
    ));
    if (mounted) await _load();
  }

  Widget _card(Map<String, dynamic> row) {
    final start = DateTime.tryParse(row['start_at']?.toString() ?? '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEAE5EA))),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _open(row),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(children: [
              const Icon(Icons.calendar_month_outlined, color: _pink, size: 24),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row['doctor_name']?.toString() ?? 'Doctor',
                  style: const TextStyle(color: _navy, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(start == null ? 'Date unavailable' : CareNotificationService.displayTime(start),
                  style: const TextStyle(color: Color(0xFF77717E), fontSize: 14)),
                const SizedBox(height: 3),
                Text(row['appointment_type']?.toString() ?? '',
                  style: const TextStyle(color: Color(0xFF77717E), fontSize: 14)),
              ])),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: _navy),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _navy, size: 22),
        tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
      title: const Text('Upcoming Appointments', style: TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800)),
    ),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: RefreshIndicator(onRefresh: _load, color: _pink,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24), children: [
            if (_loading) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: _pink)))
            else if (_error) ...[
              const Padding(padding: EdgeInsets.all(20), child: Text('Unable to load appointments.', textAlign: TextAlign.center)),
              TextButton(onPressed: _load, child: const Text('Retry', style: TextStyle(color: _pink))),
            ] else if (_rows.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Text('No upcoming appointments', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF77717E))))
            else for (final row in _rows) _card(row),
          ]),
      ),
    ))),
  );
}
