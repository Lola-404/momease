import '../../services/iot_risk_assessment_service.dart';
import '../../widgets/care_notification_bell.dart';
import 'dart:async';

import '../../widgets/chat_unread_dot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/shared_health_service.dart';
import '../../services/sos_push_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../auth/login_screen.dart';
import '../caregiver/chat_room.dart' as caregiver_chat;
import '../caregiver/caregiver_profile_screen.dart';
import '../pregnant_woman/explore_screen.dart';
import '../teleconsultation/teleconsultation_screen.dart';
import '../physical_consultation/physical_consultation_screen.dart';
import '../../controllers/physical_consultation_controller.dart';
import '../../services/teleconsultation/teleconsultation_service.dart';

class CaregiverHomeScreen extends StatefulWidget {
  const CaregiverHomeScreen({super.key});

  @override
  State<CaregiverHomeScreen> createState() => _CaregiverHomeScreenState();
}

class _CaregiverHomeScreenState extends State<CaregiverHomeScreen> {
  int _selectedIndex = 2;
  bool _isLoggingOut = false;
  final SharedHealthService _sharedHealthService = SharedHealthService();
  final TeleconsultationService _tele = TeleconsultationService();
  final PhysicalConsultationController _appointments = PhysicalConsultationController();
  int _appointmentsGeneration = 0;
  List<Map<String, dynamic>> _upcomingConsultations = [];
  bool _consultationsLoading = true;
  String? _consultationsError;

  Future<void> _loadTeleconsultations() async {
    if (!mounted || _isLoggingOut) return;
    final generation = ++_appointmentsGeneration;
    try {
      final booked = await _appointments.combinedAppointments();
      final now = DateTime.now();
      final active = booked.where((row) {
        final ends = DateTime.tryParse(row['end_at']?.toString() ?? '');
        return row['status'] == 'confirmed' && ends != null && ends.isAfter(now);
      }).toList()..sort((a, b) => DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
      if (!mounted || generation != _appointmentsGeneration || _isLoggingOut) return;
      setState(() {
        _upcomingConsultations = active;
        _consultationsLoading = false;
        _consultationsError = null;
      });
      _tele.log('caregiver_upcoming_loaded', code: active.length);
    } catch (error) {
      _tele.log('caregiver_upcoming_failed', code: error.runtimeType);
      if (!mounted || generation != _appointmentsGeneration || _isLoggingOut) return;
      setState(() {
        _upcomingConsultations = [];
        _consultationsLoading = false;
        _consultationsError = 'Upcoming care unavailable.';
      });
    }
  }

  Future<void> _openAppointments() async {
    if (!mounted || _isLoggingOut) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const PhysicalConsultationScreen(caregiver: true),
    ));
    if (mounted) await _loadTeleconsultations();
  }

  Future<void> _openUpcomingDetails(Map<String, dynamic> booking) async {
    if (!mounted || _isLoggingOut) return;
    final physical = booking['appointment_type'] == 'Physical Consultation';
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => physical
          ? PhysicalAppointmentDetailScreen(controller: _appointments, row: booking, doctor: false, caregiver: true)
          : TeleconsultationDetailScreen(booking: booking, role: 'caregiver', onChange: _loadTeleconsultations),
    ));
    if (mounted) await _loadTeleconsultations();
  }

  String _teleTime(Object? value) {
    final dt = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (dt == null) return 'Date unavailable';
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    return '${dt.day}/${dt.month}/${dt.year}  $h:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  SharedHealthSnapshot _sharedHealth = const SharedHealthSnapshot();
  bool _sharedHealthLoading = true;
  String? _sharedHealthError;
  RealtimeChannel? _sharedHealthChannel;
  Timer? _sharedHealthFallback;
  Timer? _greetingTimer;
  bool _sharedHealthFetching = false;
  int _sharedHealthGeneration = 0;
  List<Map<String, dynamic>> _sosAlerts = [];
  bool _sosLoading = true;
  bool _sosFetching = false;
  bool _sosError = false;
  StreamSubscription<RemoteMessage>? _sosMessages;

  Future<void> _loadSosAlerts() async {
    if (!mounted || _sosFetching || _isLoggingOut) return;
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    _sosFetching = true;
    try {
      final rows = await db
          .from('notifications')
          .select('notification_id,sos_alert_id,created_at,is_read')
          .eq('user_id', uid)
          .eq('type', 'sos')
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted || db.auth.currentUser?.id != uid || _isLoggingOut) return;
      setState(() {
        _sosAlerts = List<Map<String, dynamic>>.from(rows);
        _sosLoading = false;
        _sosError = false;
      });
    } catch (error) {
      debugPrint(
        '[SOS] event=home_alert_load_failed type=${error.runtimeType}',
      );
      if (mounted && db.auth.currentUser?.id == uid && !_isLoggingOut) {
        setState(() {
          _sosAlerts = [];
          _sosLoading = false;
          _sosError = true;
        });
      }
    } finally {
      _sosFetching = false;
    }
  }

  Future<void> _openSosInbox({String? eventId}) async {
    if (!mounted || _isLoggingOut) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SosInboxScreen(eventId: eventId)),
    );
    if (mounted) await _loadSosAlerts();
  }

  Future<void> _openNotifications() async {
    if (_isLoggingOut) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF17214A),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: Colors.red,
              ),
              title: const Text('Emergency SOS'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheetContext, 'sos'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: _darkPink),
              title: const Text('Teleconsultation'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheetContext, 'tele'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || _isLoggingOut) return;
    if (choice == 'sos') {
      await _openSosInbox();
    } else if (choice == 'tele') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TeleNotificationScreen()),
      );
    }
    if (mounted) await _loadSosAlerts();
  }

  @override
  void initState() {
    super.initState();
    _refreshSharedHealth();
    _loadTeleconsultations();
    unawaited(_loadSosAlerts());
    _sosMessages = FirebaseMessaging.onMessage.listen((message) {
      if (message.data['type'] == 'sos') unawaited(_loadSosAlerts());
    });
    // Refresh greeting when the time of day changes, independently of network data.
    _greetingTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    // Re-check permissions and data periodically, including if realtime is unavailable.
    _sharedHealthFallback = Timer.periodic(const Duration(seconds: 60), (_) {
      _refreshSharedHealth();
      _loadTeleconsultations();
      unawaited(_loadSosAlerts());
    });
  }

  Future<void> _refreshSharedHealth() async {
    if (_sharedHealthFetching || !mounted || _isLoggingOut) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    _sharedHealthFetching = true;
    final generation = ++_sharedHealthGeneration;
    try {
      final snapshot = await _sharedHealthService.load();
      if (!mounted || generation != _sharedHealthGeneration || _isLoggingOut || Supabase.instance.client.auth.currentUser?.id != uid) return;
      setState(() {
        _sharedHealth = snapshot;
        _sharedHealthLoading = false;
        _sharedHealthError = null;
      });
      _subscribeToMother(snapshot.accessGranted ? snapshot.motherId : null);
    } catch (error) {
      debugPrint(
        '[SharedHealth] event=refresh_failed type=${error.runtimeType}',
      );
      if (!mounted || generation != _sharedHealthGeneration || _isLoggingOut || Supabase.instance.client.auth.currentUser?.id != uid) return;
      setState(() {
        _sharedHealthLoading = false;
        _sharedHealthError = 'Shared health is unavailable. Please try again.';
        _sharedHealth = const SharedHealthSnapshot();
      });
      _subscribeToMother(null);
    } finally {
      _sharedHealthFetching = false;
    }
  }

  String? _subscribedMotherId;
  void _subscribeToMother(String? motherId) {
    if (_subscribedMotherId == motherId) return;
    final previous = _sharedHealthChannel;
    _sharedHealthChannel = null;
    _subscribedMotherId = motherId;
    if (previous != null) {
      unawaited(Supabase.instance.client.removeChannel(previous));
    }
    if (motherId == null) return;
    _sharedHealthChannel = Supabase.instance.client
        .channel('shared-health-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'health_metric_history',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: motherId,
          ),
          callback: (_) => _refreshSharedHealth(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'iot_risk_assessments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'mother_user_id',
            value: motherId,
          ),
          callback: (_) => _refreshSharedHealth(),
        )
        .subscribe();
    debugPrint('[SharedHealth] event=realtime_subscribed');
  }

  @override
  void dispose() {
    _sharedHealthGeneration++;
    _sosMessages?.cancel();
    _sharedHealthFallback?.cancel();
    _greetingTimer?.cancel();
    final channel = _sharedHealthChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  String _formatSharedTime(DateTime? time) {
    if (time == null) return 'Updated: --';
    final t = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Updated: ${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  String get _sharedHeart => _sharedHealth.heartRate == null
      ? '--'
      : _sharedHealth.heartRate!.round().toString();
  String get _sharedSleep {
    final minutes = _sharedHealth.sleepMinutes;
    if (minutes == null) return '--';
    final total = minutes.round();
    return '${total ~/ 60}h ${total % 60}m';
  }

  String get _sharedSteps => _sharedHealth.steps == null
      ? '--'
      : _sharedHealth.steps!.round().toString();

  // ===============================================================
  // COLORS
  // ===============================================================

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

                            _buildSectionTitle('Maternal Health Overview'),

                            const SizedBox(height: 8),

                            _buildMaternalHealthOverview(),

                            const SizedBox(height: 18),

                            _buildSectionTitle('Shared Health'),

                            const SizedBox(height: 8),

                            _buildSharedHealth(),

                            const SizedBox(height: 18),

                            _buildUpcomingHeader(),

                            const SizedBox(height: 8),

                            _buildUpcomingCare(),

                            const SizedBox(height: 18),

                            _buildSectionTitle('Recent Alerts'),

                            const SizedBox(height: 8),

                            _buildRecentAlerts(),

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

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_greeting()}, ${_sharedHealth.caregiverName ?? 'Caregiver'}',
                style: TextStyle(
                  color: Color(0xFF171717),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _sharedHealth.motherName == null
                    ? 'Supporting your loved one ♥'
                    : 'Supporting ${_sharedHealth.motherName} ♥',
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

  Future<void> _openCaregiverProfile() async {
    if (!mounted || _isLoggingOut) return;
    debugPrint('[CaregiverHome] event=profile_opened');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CaregiverProfileScreen()),
    );
    if (mounted) {
      await _refreshSharedHealth();
      await _loadTeleconsultations();
    }
  }

  // Profile menu: keep the existing circular profile icon.
  Widget _buildProfileButton() {
    return PopupMenuButton<String>(
      tooltip: 'Profile options',
      enabled: !_isLoggingOut,
      onSelected: (value) {
        if (value == 'profile') {
          _openCaregiverProfile();
        } else if (value == 'logout') {
          _confirmLogout();
        }
      },
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => const [
        PopupMenuItem<String>(
          value: 'profile',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_outline_rounded, color: _darkPink, size: 19),
              SizedBox(width: 10),
              Text('My Profile'),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.logout_rounded, color: _darkPink, size: 19),
              SizedBox(width: 10),
              Text('Log Out'),
            ],
          ),
        ),
      ],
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

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out of MomEase?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Log Out',
              style: TextStyle(color: _darkPink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    debugPrint('[CaregiverHome] Logout requested.');

    try {
      await SosPushService.beforeLogout();
      await Supabase.instance.client.auth.signOut();
      debugPrint('[CaregiverHome] Logout successful.');
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (error) {
      debugPrint('[CaregiverHome] Logout failed: ${error.runtimeType}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not log out. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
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
  // MATERNAL HEALTH OVERVIEW
  // ===============================================================

  Widget _buildMaternalHealthOverview() {
    final stale = IotRiskAssessmentService.isStale(_sharedHealth.riskAssessedAt);
    final risk = _sharedHealthLoading ? 'Loading...' : _sharedHealthError != null
        ? 'Unavailable' : !_sharedHealth.accessGranted ? 'Access not granted'
        : _sharedHealth.riskLevel ?? 'Not assessed';
    final color = stale ? const Color(0xFF697786) : switch (risk) {
      'Normal' => _green,
      'Moderate Risk' => const Color(0xFFC17D21),
      'High Risk' => const Color(0xFFD84A54),
      _ => const Color(0xFF697786),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7D9EC), Color(0xFFF5CDE6)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -30,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: -10,
            child: Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Risk Level (screening)',
                          style: TextStyle(
                            color: Color(0xFF7C6675),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              risk == 'Normal' && !stale ? Icons.check_circle_rounded : Icons.info_outline,
                              color: color,
                              size: 15,
                            ),
                            SizedBox(width: 5),
                            Flexible(child: Text(
                              stale ? '$risk (outdated)' : risk,
                              style: TextStyle(
                                color: Color(0xFF352631),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            )),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.health_and_safety_outlined,
                      color: Color(0xFFEBA7D0),
                      size: 19,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Container(height: 1, color: Colors.white.withValues(alpha: 0.55)),

              const SizedBox(height: 12),

              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    color: Color(0xFF765D6D),
                    size: 13,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Last assessed',
                    style: TextStyle(
                      color: Color(0xFF765D6D),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Spacer(),
                  Text(
                    _formatSharedTime(_sharedHealth.riskAssessedAt).replaceFirst('Updated: ', ''),
                    style: TextStyle(
                      color: Color(0xFF40323B),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              const Text('Experimental screening, not a medical diagnosis.', style: TextStyle(fontSize: 9, color: Color(0xFF765D6D))),
            ],
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // SHARED HEALTH
  // ===============================================================

  Widget _buildSharedHealth() {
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
                value: _sharedHeart,
                detail: _formatSharedTime(_sharedHealth.heartMeasuredAt),
                unit: 'bpm',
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
                value: _sharedSleep,
                detail: _formatSharedTime(_sharedHealth.sleepMeasuredAt),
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
                value: _sharedSteps,
                detail: _sharedHealth.stepsMeasuredAt == null ? 'Date: --' : 'Daily total: ${_sharedHealth.stepsMeasuredAt!.day}/${_sharedHealth.stepsMeasuredAt!.month}',
                unit: 'steps',
              ),
            ),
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
            const SizedBox(height: 5),
            Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8.5, color: Color(0xFF716773))),
          ],
        ],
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
          onTap: _openAppointments,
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
    if (_consultationsLoading) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: Center(child: CircularProgressIndicator(color: _darkPink)),
      );
    }
    if (_consultationsError != null) {
      return InkWell(
        onTap: _loadTeleconsultations,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEFF7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Upcoming care unavailable. Tap to retry.',
            style: TextStyle(color: _darkPink),
          ),
        ),
      );
    }
    if (_upcomingConsultations.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7E5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'No upcoming appointments.',
          style: TextStyle(fontSize: 12, color: Color(0xFF776B73)),
        ),
      );
    }
    final b = _upcomingConsultations.first;
    final physical = b['appointment_type'] == 'Physical Consultation';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openUpcomingDetails(b),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFFCE9), Color(0xFFFFF5DF)],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(physical ? Icons.local_hospital_outlined : Icons.videocam_outlined, color: _darkPink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    physical ? 'Physical Consultation' : 'Teleconsultation',
                    style: const TextStyle(
                      color: _darkPink,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dr. ${b['doctor_name']?.toString().replaceFirst(RegExp(r'^Dr\.?\s+', caseSensitive: false), '') ?? 'Doctor'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF9A6682),
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    _teleTime(b['start_at']),
                    style: const TextStyle(
                      color: Color(0xFF6B5670),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _darkPink),
          ],
        ),
      ),
    );
  }

  // ===============================================================
  // RECENT ALERTS
  // ===============================================================

  Widget _buildRecentAlerts() {
    final unread = _sosAlerts.where((row) => row['is_read'] == false).toList();
    final hasSos = unread.isNotEmpty;
    final latest = hasSos ? unread.first : null;
    final title = _sosLoading
        ? 'Loading alerts...'
        : _sosError
        ? 'Alerts unavailable. Tap to retry.'
        : hasSos
        ? 'Emergency SOS Alert'
        : 'No new SOS alerts';
    final message = hasSos
        ? 'Your linked family member needs assistance. ${_teleTime(latest?['created_at'])}'
        : 'Open notifications to view your alerts.';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _sosError
          ? _loadSosAlerts
          : () => _openSosInbox(eventId: latest?['sos_alert_id']?.toString()),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFF7F2FC), Color(0xFFFDF5FA)],
          ),
          border: Border.all(color: const Color(0xFFF0E4F1)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 35,
              height: 35,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasSos
                    ? Icons.warning_amber_rounded
                    : Icons.notifications_none_rounded,
                color: hasSos ? Colors.red : _darkPink,
                size: 18,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: hasSos ? Colors.red : const Color(0xFF3A3038),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: const TextStyle(
                      color: Color(0xFF7A7078),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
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
                  icon: Icons.favorite_border_rounded,
                  label: 'Care',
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
      onTap: () {
        if (index == 0) {
          debugPrint('[CaregiverHome] event=learn_hub_opened');
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ExploreScreen(learnOnly: true),
            ),
          );
          return;
        }
        if (index == 3) {
          _openAppointments();
          return;
        }
        if (index == 4) {
          _openCaregiverProfile();
          return;
        }
        if (index == 1) {
          debugPrint('[CaregiverHome] Opening Chat Room.');
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const caregiver_chat.ChatRoom(),
            ),
          );
          return;
        }

        setState(() {
          _selectedIndex = index;
        });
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
