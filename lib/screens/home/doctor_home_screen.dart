import '../pink_book/pink_book_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../doctor/doctor_profile_screen.dart';
import '../teleconsultation/teleconsultation_screen.dart';
import '../physical_consultation/physical_consultation_screen.dart';
import '../../controllers/physical_consultation_controller.dart';

/// MomEase Doctor Homepage.
///
/// This homepage intentionally keeps its read-only loading logic in ONE file.
/// Other complex modules (booking, payments, teleconsultation) should continue
/// using Screen -> Controller -> Service -> Supabase.
///
/// Supabase tables verified in the existing project:
///   user_accounts(user_id, full_name, role, status)
///   doctor_profiles(doctor_id, user_id, specialisation, status)
///
/// Appointment column names below follow the uploaded ERD converted to
/// snake_case. Confirm these against your live Supabase schema before release.
/// RLS must allow the logged-in doctor to SELECT only their own records.
class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({
    super.key,
    this.onPatientsTap,
    this.onBookingsTap,
    this.onTelehealthTap,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  final VoidCallback? onPatientsTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onTelehealthTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  static const Color _ink = Color(0xFF29242A);
  static const Color _muted = Color(0xFF777078);
  static const Color _pink = Color(0xFFF00087);

  final SupabaseClient _supabase = Supabase.instance.client;

  bool _loadingProfile = true;
  bool _loadingAppointments = false;
  String? _profileError;
  String? _appointmentsError;
  String _doctorName = '';
  String _specialisation = '';
  List<_TodayAppointment> _appointments = const [];
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  /// Structured diagnostic messages: never log patient names, health data,
  /// emails, authentication tokens, or Google Meet links.
  void _log(String event, {String? code, int? count}) {
    if (!kDebugMode) return;
    debugPrint('[DoctorHome] event=$event'
        '${code == null ? '' : ' code=$code'}'
        '${count == null ? '' : ' count=$count'}');
  }

  String _displayTime(DateTime value) {
    final hour12 = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour12:$minute ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String get _displayDoctorName {
    final clean = _doctorName.trim();
    if (clean.isEmpty) return 'Doctor';
    if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(clean)) {
      return clean;
    }
    return 'Dr. $clean';
  }

  Future<void> _loadDashboard() async {
    final version = ++_requestVersion;
    setState(() {
      _loadingProfile = true;
      _loadingAppointments = false;
      _profileError = null;
      _appointmentsError = null;
      _appointments = const [];
    });

    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _loadingProfile = false;
        _profileError = 'Your session has expired. Please sign in again.';
      });
      _log('session_missing');
      return;
    }

    try {
      final account = await _supabase
          .from('user_accounts')
          .select('full_name, role, status')
          .eq('user_id', user.id)
          .single();
      if (account['role'] != 'doctor' || account['status'] != 'active') {
        throw const _DashboardException(
          'This account does not have an active doctor role.',
        );
      }

      final doctor = await _supabase
          .from('doctor_profiles')
          .select('doctor_id, specialisation, status')
          .eq('user_id', user.id)
          .single();
      if (doctor['status'] != 'active') {
        throw const _DashboardException('Your doctor profile is inactive.');
      }
      final doctorId = doctor['doctor_id'];
      if (doctorId == null) {
        throw const _DashboardException('Doctor profile is incomplete.');
      }
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _doctorName = (account['full_name'] as String? ?? '').trim();
        _specialisation =
            (doctor['specialisation'] as String? ?? '').trim();
        _loadingProfile = false;
        _loadingAppointments = true;
      });
      _log('profile_loaded');
      await _loadAppointments(doctorId, version);
    } on _DashboardException catch (error) {
      _log('profile_denied');
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _loadingProfile = false;
        _loadingAppointments = false;
        _profileError = error.message;
      });
    } on PostgrestException catch (error) {
      _log('profile_database_error', code: error.code);
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _loadingProfile = false;
        _loadingAppointments = false;
        _profileError = 'Unable to load your doctor profile. Check access permissions.';
      });
    } catch (error) {
      _log('profile_load_error', code: error.runtimeType.toString());
      if (!mounted || version != _requestVersion) return;
      setState(() {
        _loadingProfile = false;
        _loadingAppointments = false;
        _profileError = 'Unable to load your profile. Please try again.';
      });
    }
  }

  Future<void> _loadAppointments(Object doctorId, int version) async {
    try {
      final rows=await PhysicalConsultationController().combinedAppointments();
      final now=DateTime.now().toUtc().add(const Duration(hours:8));
      final parsed=<_TodayAppointment>[];
      for(final row in rows){
        final start=physicalMalaysiaTime(row['start_at']);
        if(start.year!=now.year||start.month!=now.month||start.day!=now.day)continue;
        parsed.add(_TodayAppointment(id:(row['appointment_id']??row['id']).toString(),patientName:physicalText(row,'patient_name'),type:physicalText(row,'appointment_type'),status:physicalText(row,'status'),start:start,row:row));
      }
      if(!mounted||version!=_requestVersion)return;
      setState((){_appointments=parsed;_loadingAppointments=false;_appointmentsError=null;});
      _log('appointments_loaded',count:parsed.length);
    } catch(e){
      _log('appointments_load_error',code:e.runtimeType.toString());
      if(!mounted||version!=_requestVersion)return;
      setState((){_loadingAppointments=false;_appointmentsError='Unable to load appointments. Pull down to retry.';});
    }
  }
  Future<void> _openPhysical([int? appointmentId]) async {
    if(appointmentId==null&&widget.onBookingsTap!=null){widget.onBookingsTap!();return;}
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>PhysicalConsultationScreen(doctor:true,initialAppointmentId:appointmentId)));
    if(mounted)await _loadDashboard();
  }
  Future<void> _openTelehealth() async {
    if(widget.onTelehealthTap!=null){widget.onTelehealthTap!();return;}
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const TeleconsultationScreen()));
    if(mounted)await _loadDashboard();
  }

  void _showNotice(String feature) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature is not connected yet.')),
    );
  }

  void _navigate(VoidCallback? callback, String feature) {
    if (callback != null) {
      callback();
    } else {
      _showNotice(feature);
    }
  }

  Future<void> _openAppointment(_TodayAppointment appointment) async {
    if (appointment.isTeleconsultation) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>TeleconsultationDetailScreen(booking:appointment.row,role:'doctor',onChange:_loadDashboard)));
      if(mounted)await _loadDashboard();
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>PhysicalAppointmentDetailScreen(controller:PhysicalConsultationController(),row:appointment.row,doctor:true)));
      if(mounted)await _loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 360 ? 12.0 : 18.0;

    return Scaffold(
      backgroundColor: AppStyles.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    color: _pink,
                    onRefresh: _loadDashboard,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding, 24, horizontalPadding, 24,
                      ),
                      children: [
                        _header(),
                        const SizedBox(height: 25),
                        if (_loadingProfile)
                          const Center(child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: CircularProgressIndicator(),
                          ))
                        else if (_profileError != null)
                          _stateCard(
                            icon: Icons.error_outline,
                            title: 'Unable to load dashboard',
                            message: _profileError!,
                            retry: _loadDashboard,
                          )
                        else ...[
                          _sectionTitle("Today's Overview"),
                          const SizedBox(height: 10),
                          _overviewCards(),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(child: _sectionTitle("Today's Appointments")),
                              TextButton(
                                onPressed: () =>
                                    _openPhysical(),
                                child: const Text('View All'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          _appointmentSection(),
                        ],
                      ],
                    ),
                  ),
                ),
                _bottomNav(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_greeting()}, ${_loadingProfile ? 'Doctor' : _displayDoctorName}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink, fontSize: 17, fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _loadingProfile ? 'Loading doctor profile...' :
                (_specialisation.isEmpty ? 'Doctor' : _specialisation),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () =>
              _navigate(widget.onNotificationsTap, 'Notifications'),
          icon: const Icon(Icons.notifications_none_outlined, size: 24),
        ),
      ],
    );
  }

  Widget _sectionTitle(String value) => Text(
        value,
        style: const TextStyle(
          color: _ink, fontSize: 15, fontWeight: FontWeight.w800,
        ),
      );

  Widget _overviewCards() {
    final appointmentCount = _appointments.where((item) => !item.isTeleconsultation).length;
    final teleCount = _appointments.where((item) => item.isTeleconsultation).length;
    return Row(
      children: [
        Expanded(child: _statCard(
          label: 'Appointments',
          value: _loadingAppointments || _appointmentsError != null
              ? '—' : '$appointmentCount',
          icon: Icons.calendar_month_outlined,
          colors: const [Color(0xFFF0E3FF), Color(0xFFE9D9F5)],
        )),
        const SizedBox(width: 10),
        Expanded(child: _statCard(
          label: 'Teleconsultations',
          value: _loadingAppointments || _appointmentsError != null
              ? '—' : '$teleCount',
          icon: Icons.video_camera_front_outlined,
          colors: const [Color(0xFFE4ECFF), Color(0xFFDCE6F5)],
        )),
      ],
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required IconData icon,
    required List<Color> colors,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: Colors.white70,
            child: Icon(icon, size: 17, color: const Color(0xFF7A6476)),
          ),
          const SizedBox(height: 9),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: _ink)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                fontSize: 20, color: _ink, fontWeight: FontWeight.w800,
              )),
        ],
      ),
    );
  }

  Widget _stateCard({
    required IconData icon,
    required String title,
    required String message,
    Future<void> Function()? retry,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: _pink),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 4),
              Text(message,
                style: const TextStyle(fontSize: 11, height: 1.4, color: _muted)),
              if (retry != null) ...[
                const SizedBox(height: 7),
                TextButton.icon(
                  onPressed: () => retry(),
                  icon: const Icon(Icons.refresh, size: 17),
                  label: const Text('Retry'),
                ),
              ],
            ],
          )),
        ],
      ),
    );
  }

  Widget _appointmentSection() {
    if (_loadingAppointments) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 25),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_appointmentsError != null) {
      return _stateCard(
        icon: Icons.error_outline,
        title: 'Appointments unavailable',
        message: _appointmentsError!,
        retry: _loadDashboard,
      );
    }
    if (_appointments.isEmpty) {
      return _stateCard(
        icon: Icons.event_available_outlined,
        title: 'No appointments today',
        message: 'New bookings will appear here when they are confirmed.',
      );
    }
    return Column(
      children: [
        for (var i = 0; i < _appointments.length; i++) ...[
          _appointmentCard(_appointments[i]),
          if (i < _appointments.length - 1) const SizedBox(height: 9),
        ],
      ],
    );
  }

  Widget _appointmentCard(_TodayAppointment item) {
    final initials = item.patientName == 'Patient name unavailable'
        ? '?'
        : item.patientName
            .trim()
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .take(2)
            .map((part) => part[0].toUpperCase())
            .join();
    return Material(
      color: const Color(0xFFF6F3F4),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openAppointment(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xFFE7D8F1),
                child: Text(initials,
                  style: const TextStyle(
                    color: Color(0xFF8D7795),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  )),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink, fontSize: 12, fontWeight: FontWeight.w800,
                      )),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      Icon(
                        item.isTeleconsultation
                            ? Icons.videocam_outlined
                            : Icons.access_time,
                        size: 13, color: _muted,
                      ),
                      Text(_displayTime(item.start),
                          style: const TextStyle(fontSize: 10, color: _muted)),
                      Text('· ${item.type}',
                          style: const TextStyle(fontSize: 10, color: _muted)),
                      Text('· ${item.status}',
                          style: const TextStyle(fontSize: 10, color: _muted)),
                    ],
                  ),
                ],
              )),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right, size: 22, color: _muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomNav() {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(
          color: Colors.black.withValues(alpha: 0.045),
          blurRadius: 12,
          offset: const Offset(0, -3),
        )],
      ),
      child: Row(
        children: [
          _navItem('Patients', Icons.groups_outlined,
              () { if (widget.onPatientsTap != null) { widget.onPatientsTap!(); } else { Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PinkBookPatientsScreen())); } }),
          _navItem('Bookings', Icons.calendar_today_outlined,
              () => _openPhysical()),
          _navItem('Home', Icons.home_rounded, () {}, active: true),
          _navItem('Telehealth', Icons.videocam_outlined, () => _openTelehealth()),
          _navItem('Profile', Icons.person_outline,
              () {
                if (widget.onProfileTap != null) {
                  widget.onProfileTap!();
                } else {
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const DoctorProfileScreen(),
                  ));
                }
              }),
        ],
      ),
    );
  }

  Widget _navItem(
      String label, IconData icon, VoidCallback onTap, {bool active = false}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 34,
                width: 46,
                decoration: BoxDecoration(
                  color: active ? _pink : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20,
                    color: active ? Colors.white : const Color(0xFF625A62)),
              ),
              const SizedBox(height: 3),
              Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? _pink : _ink,
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayAppointment {
  const _TodayAppointment({
    required this.id,
    required this.patientName,
    required this.type,
    required this.status,
    required this.start,
    required this.row,
  });
  final String id;
  final String patientName;
  final String type;
  final String status;
  final DateTime start;
  final Map<String,dynamic> row;

  bool get isTeleconsultation =>
      type.toLowerCase().contains('tele') || type.toLowerCase().contains('online');
}

class _DashboardException implements Exception {
  const _DashboardException(this.message);
  final String message;
}
