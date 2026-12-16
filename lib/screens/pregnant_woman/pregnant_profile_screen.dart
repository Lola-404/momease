import '../../widgets/premium_gate.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:momease/widgets/snackbar.dart';
import 'package:momease/widgets/success_dialog.dart';
import 'package:momease/widgets/error_dialog.dart';
import 'package:momease/widgets/confirmation_dialog.dart';
import 'package:momease/utils/app_styles.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;
import '../auth/login_screen.dart';
import '../home/pregnant_home_screen.dart';
import '../physical_consultation/physical_consultation_screen.dart';
import 'chat_room.dart' as pregnant_chat;
import 'explore_screen.dart';
import 'package:momease/screens/pregnant_woman/premium_package_details.dart';
import 'package:momease/services/premium_service.dart';
import 'package:momease/screens/pregnant_woman/health_records_screen.dart';

class _CaregiverProfile {
  const _CaregiverProfile({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.shared = false,
    this.partialSharing = false,
    this.sharingKnown = true,
  });
  final String id;
  final String name;
  final String? avatarUrl;
  final bool shared;
  final bool partialSharing;
  final bool sharingKnown;
}

class PregnantProfileScreen extends StatefulWidget {
  const PregnantProfileScreen({super.key, this.isPremium = false});
  // Only pass true after verifying Premium access from Supabase.
  final bool isPremium;
  @override
  State<PregnantProfileScreen> createState() => _PregnantProfileScreenState();
}

class _PregnantProfileScreenState extends State<PregnantProfileScreen> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _purple = Color(0xFF9D63D8);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _line = Color(0xFFF0EDF0);
  bool _loggingOut = false;
  bool _checkingPremium = true;
  bool _isPremium = false;
  bool _loadingProfile = true;
  String? _avatarUrl;
  String? _pregnancyStage;
  DateTime? _expectedDeliveryDate;

  // Linked Caregiver: invitation is managed by Supabase RPC, not client writes.
  Timer? _caregiverTimer;
  bool _loadingCaregiver = false;
  bool _generatingCode = false;
  bool _caregiverLoadFailed = false;
  String? _caregiverCode;
  DateTime? _caregiverExpiresAt;
  List<_CaregiverProfile> _activeCaregivers = <_CaregiverProfile>[];
  bool _savingCaregiverOrder = false;
  bool _hasPendingInvitation = false;
  int get _activeCaregiverCount => _activeCaregivers.length;
  DateTime _countdownNow = DateTime.now();

  User? get _user => Supabase.instance.client.auth.currentUser;
  @override
  void initState() {
    super.initState();
    _isPremium = false;
    _refreshPremiumStatus();
    _loadProfileData();
    _caregiverTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_caregiverExpiresAt != null) {
        setState(() => _countdownNow = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _caregiverTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshPremiumStatus() async {
    if (!mounted) return;
    setState(() { _checkingPremium = true; _isPremium = false; });
    try {
      debugPrint('[PregnantProfile] Checking Premium status from Supabase.');
      final bool active = await PremiumService.instance.isPremiumActive();
      if (!mounted) return;
      setState(() => _isPremium = active);
      debugPrint('[PregnantProfile] Premium active: $active');
      if (active) {
        // Reload server-owned invitation when Premium is confirmed.
        await _loadCaregiverLink();
      }
    } catch (error, stackTrace) {
      debugPrint('[PregnantProfile] Premium status check failed: $error');
      debugPrintStack(
        label: '[PregnantProfile] Premium status stack trace',
        stackTrace: stackTrace,
      );
    } finally {
      if (mounted) setState(() => _checkingPremium = false);
    }
  }

  Future<void> _loadProfileData() async {
    final user = _user;
    if (user == null) {
      if (mounted) setState(() => _loadingProfile = false);
      return;
    }

    try {
      debugPrint('[PregnantProfile] Loading profile information.');
      final supabase = Supabase.instance.client;

      final account = await supabase
          .from('user_accounts')
          .select('avatar_url')
          .eq('user_id', user.id)
          .maybeSingle();

      final pregnancy = await supabase
          .from('pregnancy_profiles')
          .select('pregnancy_stage, expected_delivery_date')
          .eq('user_id', user.id)
          .maybeSingle();

      DateTime? dueDate;
      final dueValue = pregnancy?['expected_delivery_date']?.toString();
      if (dueValue != null && dueValue.isNotEmpty) {
        dueDate = DateTime.tryParse(dueValue);
      }

      if (!mounted) return;
      setState(() {
        _avatarUrl = account?['avatar_url']?.toString().trim();
        _pregnancyStage = pregnancy?['pregnancy_stage']?.toString().trim();
        _expectedDeliveryDate = dueDate;
        _loadingProfile = false;
      });
    } catch (error, stackTrace) {
      debugPrint('[PregnantProfile] Profile information load failed: $error');
      debugPrintStack(
        label: '[PregnantProfile] Profile load stack trace',
        stackTrace: stackTrace,
      );
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  String get _formattedPregnancyStage {
    final currentWeek = _pregnancyWeek;
    if (currentWeek != null) {
      if (currentWeek < 14) return 'First Trimester';
      if (currentWeek < 28) return 'Second Trimester';
      return 'Third Trimester';
    }
    final raw = _pregnancyStage?.trim();
    if (raw == null || raw.isEmpty) return 'Pregnancy';

    final normalized = raw.toLowerCase().replaceAll('_', ' ').trim();
    if (normalized.contains('first')) return 'First Trimester';
    if (normalized.contains('second')) return 'Second Trimester';
    if (normalized.contains('third')) return 'Third Trimester';

    return normalized
        .split(RegExp(r'\\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  int? get _pregnancyWeek {
    final dueDate = _expectedDeliveryDate;
    if (dueDate == null) return null;

    final today = DateUtils.dateOnly(DateTime.now());
    final due = DateUtils.dateOnly(dueDate);
    final daysUntilDue = due.difference(today).inDays;
    final gestationalDays = 280 - daysUntilDue;
    return (gestationalDays ~/ 7).clamp(0, 42).toInt();
  }

  String get _pregnancySummary {
    final week = _pregnancyWeek;
    if (week == null) return _formattedPregnancyStage;
    return 'Week $week • $_formattedPregnancyStage';
  }

  String get _displayName {
    final metadata = _user?.userMetadata ?? {};
    for (final key in ['full_name', 'display_name', 'name']) {
      final value = metadata[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    final email = _user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'MomEase Mama';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    MomEaseSnackBar.showInfo(context, message: message);
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  void _openAppointments() {
    if (!mounted) return;
    debugPrint('[PregnantProfile] Opening Appointments');
    _openPage(const PhysicalConsultationScreen());
  }

  Future<void> _openChatRoom() async {
    if (!await PremiumGate.require(context) || !mounted) return;
    debugPrint('[PregnantProfile] Opening Chat Room');
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const pregnant_chat.ChatRoom()),
    );
  }

  void _goHome() {
    debugPrint('[PregnantProfile] Navigating to Home');
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => const PregnantHomeScreen()),
    );
  }

  void _showPremium() {
    debugPrint('[PregnantProfile] Premium benefits opened');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _line,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFD6A22C),
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'MomEase Premium',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _navy,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enjoy more care and convenience.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey, fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  _premiumDetailRow(
                    Icons.favorite_outline_rounded,
                    'Health Records',
                    'Access your health information.',
                  ),
                  const SizedBox(height: 14),
                  _premiumDetailRow(
                    Icons.people_outline_rounded,
                    'Linked Caregiver',
                    'Connect with your caregiver.',
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'More Premium benefits will be announced soon.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey, fontSize: 11, height: 1.4),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'RM 88',
                    style: TextStyle(
                      color: _pink,
                      fontSize: 35,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'ONE-TIME PAYMENT',
                    style: TextStyle(
                      color: _grey,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openPremiumDetails();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Upgrade to Premium',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _premiumDetailRow(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFCE4F0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _pink, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(color: _grey, fontSize: 11, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text('Are you sure you want to log out of MomEase?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Log Out', style: TextStyle(color: _pink)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      debugPrint('[PregnantProfile] Logging out');
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (error) {
      debugPrint('[PregnantProfile] Logout failed: $error');
      if (mounted) {
        MomEaseSnackBar.showError(
          context,
          message: 'Unable to log out. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = (constraints.maxWidth * 0.05).clamp(
                    16.0,
                    22.0,
                  );
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      12,
                      horizontalPadding,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 28),
                            _buildIdentity(),
                            const SizedBox(height: 24),
                            _buildQuickLinks(),
                            const SizedBox(height: 26),
                            _buildSectionHeading(),
                            const SizedBox(height: 8),
                            _buildCaregiverCard(),
                            const SizedBox(height: 26),
                            if (_checkingPremium)
                              _buildPremiumChecking()
                            else if (!_isPremium)
                              _buildPremiumCard(),
                            if (_checkingPremium || !_isPremium)
                              const SizedBox(height: 26),
                            _buildSettings(),
                            const SizedBox(height: 22),
                            _buildLogoutButton(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // HEADER
  // ==========================================================
  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: _goHome,
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _navy,
            size: 20,
          ),
          tooltip: 'Back',
        ),
        const Expanded(
          child: Text(
            'My Profile',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 48),
      ],
    );
  }

  // ==========================================================
  // USER INFORMATION
  // ==========================================================
  Widget _buildIdentity() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF9E3EE)),
        boxShadow: [
          BoxShadow(
            color: _pink.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 82,
            height: 82,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFF7BFD9), width: 2),
            ),
            child: ClipOval(
              child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                  ? Image.network(
                      _avatarUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _avatarFallback(),
                    )
                  : _avatarFallback(),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _loadingProfile
                      ? 'Loading pregnancy details...'
                      : _pregnancySummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _grey,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                if (_isPremium) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE4F0),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: _pink,
                          size: 15,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Premium Member',
                          style: TextStyle(
                            color: _pink,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarFallback() {
    return Container(
      color: const Color(0xFFFCE4F0),
      alignment: Alignment.center,
      child: const Icon(Icons.person_rounded, color: _pink, size: 40),
    );
  }

  // ==========================================================
  // BOOKINGS AND HEALTH RECORDS
  // ==========================================================
  Widget _buildQuickLinks() {
    return Row(
      children: [
        Expanded(
          child: _buildQuickCard(
            title: 'My Bookings',
            icon: Icons.calendar_month_outlined,
            background: const Color(0xFFF7D9EC),
            foreground: _pink,
            locked: false,
            onTap: _openAppointments,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildQuickCard(
            title: 'Health Records',
            icon: Icons.favorite_border_rounded,
            background: _isPremium
                ? const Color(0xFFF1E3FA)
                : const Color(0xFFE8E6E9),
            foreground: _isPremium ? _purple : const Color(0xFF97919B),
            locked: !_isPremium,
            onTap: () async {
              if (!await PremiumGate.require(context) || !mounted) return;
              if (!_isPremium) {
                _showPremium();
              } else {
                debugPrint('[PregnantProfile] Opening Health Records');
                _openPage(const HealthRecordsScreen());
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCard({
    required String title,
    required IconData icon,
    required Color background,
    required Color foreground,
    required bool locked,
    required VoidCallback onTap,
  }) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 65,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: locked ? const Color(0xFF89838D) : foreground,
                  size: 22,
                ),

                const SizedBox(width: 8),

                Flexible(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: locked ? const Color(0xFF77717A) : _navy,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      if (locked) ...[
                        const SizedBox(height: 3),
                        const Text(
                          'PREMIUM ONLY',
                          style: TextStyle(
                            color: Color(0xFF89838D),
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (locked) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: Color(0xFF89838D),
                    size: 14,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // LINKED CAREGIVER - PHASE 1: PREMIUM MOTHER INVITATION
  // ==========================================================
  // The RPC enforces Premium, sequential invitations and a 3-caregiver limit.
  // Never log the actual six-digit linking code.

  Map<String, dynamic>? _firstRpcRow(dynamic response) {
    if (response is List) {
      if (response.isEmpty) return null;
      final first = response.first;
      if (first is Map) return Map<String, dynamic>.from(first);
    }
    if (response is Map) return Map<String, dynamic>.from(response);
    return null;
  }

  Future<void> _loadCaregiverLink() async {
    if (_loadingCaregiver || _generatingCode || _updatingAppointmentSharing || _savingCaregiverOrder) return;
    if (Supabase.instance.client.auth.currentUser == null) return;
    if (!mounted) return;
    setState(() {
      _loadingCaregiver = true;
      _caregiverLoadFailed = false;
    });
    try {
      debugPrint('[CaregiverLink] STEP 1: Reading own link via RPC.');
      final response = await Supabase.instance.client
          .rpc('get_my_caregiver_link')
          .timeout(const Duration(seconds: 20));
      final rows = response is List
          ? response
                .whereType<Map>()
                .map((r) => Map<String, dynamic>.from(r))
                .toList()
          : response is Map
          ? <Map<String, dynamic>>[Map<String, dynamic>.from(response)]
          : <Map<String, dynamic>>[];
      final activeResponse = await Supabase.instance.client
          .rpc('get_my_active_caregivers_for_appointments')
          .timeout(const Duration(seconds: 20));
      if (activeResponse is! List) {
        throw StateError('Invalid caregiver list response');
      }
      final activeRows = activeResponse.whereType<Map>()
          .map((r) => Map<String, dynamic>.from(r)).toList();
      final pendingRows = rows
          .where((r) => r['link_status'] == 'pending')
          .toList();
      final pending = pendingRows.isEmpty ? null : pendingRows.first;

      final profiles = <_CaregiverProfile>[];
      for (final row in activeRows) {
        final name = row['caregiver_name']?.toString().trim() ?? '';
        final caregiverId = row['caregiver_user_id']?.toString() ?? '';
        if (!_validCaregiverUuid(caregiverId)) {
          throw StateError('Invalid caregiver identity');
        }
        // Sharing lookup must never prevent the caregiver directory loading.
        bool shared = row['sharing_enabled'] == true;
        bool partial = !shared && row['any_sharing'] == true;
        bool known = row['sharing_enabled'] is bool && row['any_sharing'] is bool;
        try {
          final status = await Supabase.instance.client
              .rpc('caregiver_appointment_sharing_status',
                  params: {'p_caregiver': caregiverId})
              .timeout(const Duration(seconds: 5));
          if (status is bool) {
            shared = status;
            partial = !shared && row['any_sharing'] == true;
            known = shared || row['any_sharing'] is bool;
          }
        } catch (e) {
          debugPrint('[AppointmentSharing] Status lookup failed: ${e.runtimeType}');
        }
        profiles.add(_CaregiverProfile(
          id: caregiverId,
          name: name.isEmpty ? 'Caregiver' : name,
          avatarUrl: row['caregiver_avatar_url']?.toString(),
          shared: shared,
          partialSharing: partial,
          sharingKnown: known,
        ));
      }
      final savedOrder =
          (_user?.userMetadata?['caregiver_display_order'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      profiles.sort((a, b) {
        final ai = savedOrder.indexOf(a.id);
        final bi = savedOrder.indexOf(b.id);
        if (ai == -1 && bi == -1) return 0;
        if (ai == -1) return 1;
        if (bi == -1) return -1;
        return ai.compareTo(bi);
      });
      if (!mounted) return;
      setState(() {
        _activeCaregivers = profiles;
        _hasPendingInvitation = pending != null;
        _caregiverCode = pending?['linking_code']?.toString();
        _caregiverExpiresAt = DateTime.tryParse(
          pending?['code_expires_at']?.toString() ?? '',
        )?.toLocal();
        _countdownNow = DateTime.now();
        _caregiverLoadFailed = false;
      });
      debugPrint('[CaregiverLink] STEP 1: Link state loaded.');
    } catch (error, stackTrace) {
      debugPrint('[CaregiverLink] STEP 1 failed: ${error is PostgrestException ? error.code : error.runtimeType}');
      debugPrintStack(
        label: '[CaregiverLink] Load link stack trace',
        stackTrace: stackTrace,
      );
      if (mounted) setState(() => _caregiverLoadFailed = true);
    } finally {
      if (mounted) setState(() => _loadingCaregiver = false);
    }
  }

  Future<void> _reorderCaregivers(int oldIndex, int newIndex) async {
    if (_savingCaregiverOrder || _loadingCaregiver || _updatingAppointmentSharing) return;
    final previous = List<_CaregiverProfile>.from(_activeCaregivers);
    if (newIndex > oldIndex) newIndex--;
    if (oldIndex == newIndex) return;
    final updated = List<_CaregiverProfile>.from(previous);
    updated.insert(newIndex, updated.removeAt(oldIndex));
    HapticFeedback.selectionClick();
    setState(() {
      _activeCaregivers = updated;
      _savingCaregiverOrder = true;
    });
    try {
      final user = _user;
      if (user == null) throw StateError('Not signed in');
      // Persist display order in Supabase Auth metadata without modifying
      // caregiver_links or the security-sensitive invitation RPCs.
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          data: {
            ...?user.userMetadata,
            'caregiver_display_order': updated.map((e) => e.id).toList(),
          },
        ),
      );
      if (!mounted) return;
      MomEaseSnackBar.showSuccess(context, message: 'Caregiver order saved.');
    } catch (e) {
      debugPrint('[CaregiverLink] Reorder failed: $e');
      if (!mounted) return;
      setState(() => _activeCaregivers = previous);
      MomEaseSnackBar.showError(
        context,
        message: 'Could not save caregiver order. Try again.',
      );
    } finally {
      if (mounted) setState(() => _savingCaregiverOrder = false);
    }
  }

  Widget _caregiverAvatar(_CaregiverProfile caregiver, int index) {
    final accent = index == 0 ? _pink : _purple;
    final url = caregiver.avatarUrl;
    return Container(
      width: 46,
      height: 46,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
      ),
      child: ClipOval(
        child: url != null && url.trim().isNotEmpty
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    _caregiverAvatarFallback(caregiver),
              )
            : _caregiverAvatarFallback(caregiver),
      ),
    );
  }

  Widget _caregiverAvatarFallback(_CaregiverProfile caregiver) {
    final initials = caregiver.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();
    return Container(
      color: const Color(0xFFFFEAF3),
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: const TextStyle(
          color: _pink,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    );
  }

  bool _validCaregiverUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  bool _updatingAppointmentSharing = false;

  Future<void> _shareAppointments(_CaregiverProfile caregiver) async {
    if (_updatingAppointmentSharing || _loadingCaregiver || _savingCaregiverOrder) return;
    if (!_validCaregiverUuid(caregiver.id)) {
      MomEaseSnackBar.showError(context, message: 'Unable to identify caregiver.');
      return;
    }
    setState(() => _updatingAppointmentSharing = true);
    final client = Supabase.instance.client;
    try {
      final status = await client.rpc('caregiver_appointment_sharing_status',
          params: {'p_caregiver': caregiver.id});
      if (status is! bool) throw StateError('Invalid sharing status');
      if (!mounted) return;
      final directory = await client.rpc('get_my_active_caregivers_for_appointments');
      final current = directory is List ? directory.whereType<Map>().where((r) => r['caregiver_user_id']?.toString() == caregiver.id).toList() : <Map>[];
      if (current.length != 1) throw StateError('Caregiver not available');
      final anySharing = current.first['any_sharing'];
      if (!status && anySharing is! bool) {
        if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to verify sharing status.');
        return;
      }
      if (!mounted) return;
      final stopping = status || anySharing == true;
      setState(() {
        _activeCaregivers = _activeCaregivers.map((item) => item.id == caregiver.id
            ? _CaregiverProfile(id: item.id, name: item.name,
                avatarUrl: item.avatarUrl, shared: status,
                partialSharing: !status && anySharing == true)
            : item).toList();
      });
      final confirmed = await MomEaseConfirmationDialog.show(context,
          title: stopping ? 'Stop sharing?' : 'Share caregiver access?',
          message: stopping
              ? 'This caregiver will lose access to shared health and care information.'
              : 'Allow this caregiver to access your shared health and care information?',
          confirmText: stopping ? 'Stop sharing' : 'Allow', isDestructive: stopping);
      if (confirmed != true || !mounted) return;
      await client.rpc('set_caregiver_appointment_sharing',
          params: {'p_caregiver': caregiver.id, 'p_allowed': !stopping});
      final saved = await client.rpc('caregiver_appointment_sharing_status',
          params: {'p_caregiver': caregiver.id});
      if (saved != !stopping) throw StateError('Sharing state not confirmed');
      if (!mounted) return;
      setState(() {
        _activeCaregivers = _activeCaregivers.map((item) => item.id == caregiver.id
          ? _CaregiverProfile(id: item.id, name: item.name, avatarUrl: item.avatarUrl, shared: saved == true)
          : item).toList();
      });
      MomEaseSnackBar.showSuccess(context,
          message: stopping ? 'Sharing disabled.' : 'Sharing enabled.');
    } on PostgrestException catch (e) {
      debugPrint('[AppointmentSharing] RPC error code: ${e.code}');
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to update sharing.');
    } catch (e) {
      debugPrint('[AppointmentSharing] Failure type: ${e.runtimeType}');
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to update sharing.');
    } finally {
      if (mounted) setState(() => _updatingAppointmentSharing = false);
    }
  }

  Widget _buildCaregiverTile(_CaregiverProfile caregiver, int index) {
    final first = index == 0;
    final accent = first ? _pink : _purple;
    return Container(
      key: ValueKey(caregiver.id),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFF0DCE9)),
      ),
      child: Row(
        children: [
          Container(
            width: 33,
            height: 33,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: first ? const Color(0xFFFCE4F0) : const Color(0xFFF1E5FA),
              shape: BoxShape.circle,
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 9),
          _caregiverAvatar(caregiver, index),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caregiver.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF42B883),
                      size: 14,
                    ),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Active Caregiver',
                        style: TextStyle(color: _grey, fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(tooltip: !caregiver.sharingKnown ? 'Check sharing status' : caregiver.partialSharing ? 'Partial sharing — stop sharing' : caregiver.shared ? 'Stop sharing' : 'Manage sharing',onPressed:(_loadingCaregiver || _updatingAppointmentSharing || _savingCaregiverOrder) ? null : ()=>_shareAppointments(caregiver),icon:Icon(!caregiver.sharingKnown ? Icons.help_outline_rounded : (caregiver.shared || caregiver.partialSharing) ? Icons.lock_open_rounded : Icons.lock_outline_rounded,color:!caregiver.sharingKnown ? _grey : caregiver.shared ? const Color(0xFF23734D) : caregiver.partialSharing ? const Color(0xFF98661F) : _purple,size:20)),
          ReorderableDelayedDragStartListener(
            index: index,
            enabled: !_savingCaregiverOrder && !_loadingCaregiver && !_updatingAppointmentSharing,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.drag_indicator_rounded, color: _grey, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Duration get _remainingCaregiverTime {
    final expiresAt = _caregiverExpiresAt;
    if (expiresAt == null) return Duration.zero;
    final remaining = expiresAt.difference(_countdownNow);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get _hasValidCaregiverCode =>
      _hasPendingInvitation &&
      _caregiverCode != null &&
      _caregiverCode!.length == 6 &&
      _remainingCaregiverTime > Duration.zero;

  String get _caregiverCountdown {
    final seconds = _remainingCaregiverTime.inSeconds;
    final minutesPart = (seconds ~/ 60).toString().padLeft(2, '0');
    final secondsPart = (seconds % 60).toString().padLeft(2, '0');
    return '$minutesPart:$secondsPart';
  }

  Future<void> _generateCaregiverCode() async {
    if (_generatingCode ||
        _loadingCaregiver ||
        _checkingPremium ||
        _caregiverLoadFailed) {
      return;
    }
    if (!_isPremium) {
      _showPremium();
      return;
    }
    if (_activeCaregiverCount >= 3) {
      MomEaseSnackBar.showInfo(
        context,
        message: 'Maximum 3 caregivers already linked.',
      );
      return;
    }
    if (_hasValidCaregiverCode) {
      MomEaseSnackBar.showInfo(
        context,
        message: 'Please use the existing invitation code.',
      );
      return;
    }
    setState(() => _generatingCode = true);
    try {
      debugPrint('[CaregiverLink] STEP 2: Requesting secure code from RPC.');
      final response = await Supabase.instance.client
          .rpc('generate_caregiver_code')
          .timeout(const Duration(seconds: 20));
      final row = _firstRpcRow(response);
      final code = row?['linking_code']?.toString();
      final expiry = DateTime.tryParse(
        row?['code_expires_at']?.toString() ?? '',
      )?.toLocal();
      if (code == null ||
          !RegExp(r'^\d{6}$').hasMatch(code) ||
          expiry == null) {
        throw StateError('Invalid code or expiry returned by the server.');
      }
      if (!mounted) return;
      setState(() {
        _hasPendingInvitation = true;
        _caregiverCode = code;
        _caregiverExpiresAt = expiry;
        _caregiverLoadFailed = false;
        _countdownNow = DateTime.now();
      });
      debugPrint('[CaregiverLink] STEP 2: Code generated successfully.');
      MomEaseSnackBar.showSuccess(
        context,
        message: 'Invitation code generated. Valid for 15 minutes.',
      );
    } catch (error, stackTrace) {
      debugPrint('[CaregiverLink] STEP 2 failed: $error');
      debugPrintStack(
        label: '[CaregiverLink] Generate code stack trace',
        stackTrace: stackTrace,
      );
      if (mounted) {
        MomEaseSnackBar.showError(
          context,
          message:
              'Unable to generate code. Please check your connection and try again.',
        );
      }
      // A request might have succeeded despite a network timeout.
      // Reload from Supabase after the busy flag is cleared.
    } finally {
      if (mounted) {
        setState(() => _generatingCode = false);
        await _loadCaregiverLink();
      }
    }
  }

  Future<void> _copyCaregiverCode() async {
    if (!_hasValidCaregiverCode) return;
    await Clipboard.setData(ClipboardData(text: _caregiverCode!));
    if (!mounted) return;
    debugPrint('[CaregiverLink] Invitation copied to clipboard.');
    MomEaseSnackBar.showSuccess(context, message: 'Invitation code copied.');
  }

  Widget _buildSectionHeading() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Linked Caregiver',
            style: TextStyle(
              color: Color(0xFF282228),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (!_checkingPremium && !_isPremium)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, color: _grey, size: 14),
              SizedBox(width: 4),
              Text(
                'PREMIUM ONLY',
                style: TextStyle(
                  color: _grey,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildCaregiverCard() {
    if (_checkingPremium || (_loadingCaregiver && _activeCaregivers.isEmpty)) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFF8EDF5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: _pink),
            ),
            SizedBox(width: 12),
            Expanded(child: Text('Checking caregiver status...')),
          ],
        ),
      );
    }

    if (!_isPremium) {
      return Material(
        color: const Color(0xFFF0EEF1),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: _showPremium,
          borderRadius: BorderRadius.circular(14),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.people_outline_rounded, color: _grey),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No Caregiver Linked',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Upgrade to connect a caregiver',
                        style: TextStyle(color: _grey, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.lock_outline_rounded, color: _grey),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8EDF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF2DAE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.white,
                radius: 22,
                child: Icon(Icons.people_outline_rounded, color: _pink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _caregiverLoadFailed ? 'My Caregivers' : 'My Caregivers  ·  $_activeCaregiverCount/3',
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _caregiverLoadFailed ? 'Unable to load caregiver status.' : _activeCaregiverCount >= 3
                          ? 'All caregiver slots are filled.'
                          : _hasValidCaregiverCode
                          ? 'Share this code with one trusted caregiver.'
                          : 'Invite your next caregiver.',
                      style: const TextStyle(color: _grey, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_activeCaregivers.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(Icons.drag_indicator_rounded, color: _grey, size: 15),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Hold and drag to reorder priority',
                      style: TextStyle(color: _grey, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _activeCaregivers.length,
              onReorder: _reorderCaregivers,
              proxyDecorator: (child, index, animation) => Material(
                color: Colors.transparent,
                elevation: 6,
                borderRadius: BorderRadius.circular(15),
                child: child,
              ),
              itemBuilder: (context, index) =>
                  _buildCaregiverTile(_activeCaregivers[index], index),
            ),
          ],
          if (!_caregiverLoadFailed && _activeCaregiverCount < 3 && !_hasValidCaregiverCode) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: const Color(0xFFDCC4E9),
                  style: BorderStyle.solid,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.person_add_alt_1_outlined,
                    color: _purple,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${3 - _activeCaregiverCount} caregiver slot${3 - _activeCaregiverCount == 1 ? '' : 's'} available',
                    style: const TextStyle(color: _grey, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
          if (_caregiverLoadFailed) ...[
            const SizedBox(height: 14),
            const Text(
              'Could not check invitation status. Try again.',
              style: TextStyle(color: Colors.redAccent, fontSize: 11),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _loadCaregiverLink,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Retry'),
            ),
          ] else if (_hasValidCaregiverCode) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text(
                    'YOUR 6-DIGIT CODE',
                    style: TextStyle(
                      color: _grey,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    _caregiverCode!,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 7,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Expires in $_caregiverCountdown',
                    style: const TextStyle(
                      color: _pink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _copyCaregiverCode,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy Code'),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Only one invitation can be active at a time. '
              'After it expires, you can generate a new code.',
              style: TextStyle(color: _grey, fontSize: 11),
            ),
          ] else if (_activeCaregiverCount >= 3) ...[
            const SizedBox(height: 12),
            const Text(
              'Maximum 3 caregivers connected.',
              style: TextStyle(color: _grey, fontSize: 11),
            ),
          ] else ...[
            const SizedBox(height: 14),
            if (_hasPendingInvitation)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'The previous invitation has expired.',
                  style: TextStyle(color: _grey, fontSize: 11),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _generatingCode ? null : _generateCaregiverCode,
                icon: _generatingCode
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.add_link_rounded),
                label: Text(
                  _generatingCode ? 'Generating...' : 'Generate Code',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _pink,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // MOMEASE PREMIUM
  // ==========================================================
  Future<void> _openPremiumDetails() async {
    debugPrint('[PregnantProfile] Opening Premium Package Details');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PremiumPackageDetailsScreen(),
      ),
    );
    if (!mounted) return;
    debugPrint('[PregnantProfile] Refreshing Premium status after return.');
    await _refreshPremiumStatus();
    await _loadCaregiverLink();
  }

  Widget _buildPremiumCard() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openPremiumDetails,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE0EC), Color(0xFFF4DDF8), Color(0xFFE8D8FF)],
          ),
          boxShadow: [
            BoxShadow(
              color: _purple.withValues(alpha: 0.10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Premium header
            Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFD6A22C),
                    size: 27,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MomEase Premium',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'More care, more peace of mind',
                        style: TextStyle(
                          color: Color(0xFF725D75),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.auto_awesome_rounded, color: _pink, size: 22),
              ],
            ),
            const SizedBox(height: 18),
            // Price
            Align(
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'RM ',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: '88',
                          style: TextStyle(
                            fontSize: 35,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    style: TextStyle(color: _pink, height: 1),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'ONE-TIME PAYMENT',
                    style: TextStyle(
                      color: Color(0xFF725D75),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // Upgrade button
            Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF52E91), Color(0xFFB632E8)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openPremiumDetails,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Upgrade to Premium',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            // View details
            Center(
              child: TextButton(
                onPressed: _openPremiumDetails,
                child: const Text(
                  'View Premium Benefits',
                  style: TextStyle(
                    color: Color(0xFF725D75),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumChecking() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: _purple),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Checking MomEase Premium status...',
              style: TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SETTINGS - NO GREY OUTER CONTAINER
  // ==========================================================
  Widget _buildSettings() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1EDF0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            title: 'Personal Information',
            icon: Icons.person_outline_rounded,
            onTap: _openPersonalInformation,
          ),
          _buildSettingTile(
            title: 'Account Security',
            icon: Icons.shield_outlined,
            onTap: () => _openPage(const _AccountSecurityPage()),
          ),
          _buildSettingTile(
            title: 'Notification Settings',
            icon: Icons.notifications_none_rounded,
            onTap: () => _openPage(const _NotificationSettingsPage()),
          ),
          _buildSettingTile(
            title: 'Help & Support',
            icon: Icons.help_outline_rounded,
            onTap: () => _openPage(const _HelpSupportPage()),
            last: true,
          ),
        ],
      ),
    );
  }

  Future<void> _openPersonalInformation() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PersonalInfoPage(
          name: _displayName,
          email: _user?.email ?? 'Not available',
          avatarUrl: _avatarUrl,
        ),
      ),
    );
    if (!mounted) return;
    await _loadProfileData();
  }

  Widget _buildSettingTile({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    bool last = false,
  }) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: const Color(0xFFFCE4F0),
                    child: Icon(icon, color: _pink, size: 21),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _grey,
                    size: 23,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!last)
          const Divider(
            color: Color(0xFFF3F0F3),
            height: 1,
            thickness: 1,
            indent: 56,
          ),
      ],
    );
  }

  // ==========================================================
  // LOG OUT
  // ==========================================================
  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _loggingOut ? null : _logout,
        icon: _loggingOut
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.logout_rounded, size: 21),
        label: const Text(
          'Log Out',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFFCE4E4),
          foregroundColor: const Color(0xFFC53B4D),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // BOTTOM NAVIGATION
  // Matches PregnantHomeScreen dimensions and styling
  // ==========================================================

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
                  icon: Icons.explore_outlined,
                  label: 'Explore',
                  onTap: () async {
                    if (!await PremiumGate.require(context) || !mounted) return;
                    debugPrint(
                      '[PregnantProfileScreen] Opening Explore from bottom navigation',
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExploreScreen(),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat',
                  onTap: _openChatRoom,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  onTap: _goHome,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  icon: Icons.calendar_month_outlined,
                  label: 'Appts',
                  onTap: _openAppointments,
                ),
              ),
              Expanded(child: _buildSelectedProfileNavItem()),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // UNSELECTED NAV ITEM
  // ==========================================================

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: const Color(0xFF5C505A)),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF5C505A),
                fontSize: 8.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // SELECTED PROFILE NAV ITEM
  // Same design as selected Home button
  // ==========================================================

  Widget _buildSelectedProfileNavItem() {
    return SizedBox(
      height: double.infinity,
      child: Center(
        child: Container(
          width: 51,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFD91C78),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD91C78).withValues(alpha: 0.20),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_rounded, color: Colors.white, size: 19),
              SizedBox(height: 1),
              Text(
                'Profile',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SHARED PROFILE SUBPAGE
// ============================================================
class _ProfileSubpage extends StatelessWidget {
  const _ProfileSubpage({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17214A),
        elevation: 0,
        centerTitle: true,

        automaticallyImplyLeading: false,

        leading: IconButton(
          onPressed: () {
            debugPrint('[ProfileSubpage] Back button pressed.');
            Navigator.of(context).pop();
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF17214A),
            size: 22,
          ),
          tooltip: 'Back',
        ),

        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),

      // Keep every profile subpage anchored directly below its AppBar.
      // Scrolling still supports small phones, keyboards and text scaling.
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PERSONAL INFORMATION
// ============================================================
class _PersonalInfoPage extends StatefulWidget {
  const _PersonalInfoPage({
    required this.name,
    required this.email,
    required this.avatarUrl,
  });

  final String name;
  final String email;
  final String? avatarUrl;

  @override
  State<_PersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<_PersonalInfoPage> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _line = Color(0xFFE9E2E7);

  final ImagePicker _picker = ImagePicker();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _avatarUrl;
  String _name = '';
  String _email = '';
  String? _loadError;
  DateTime? _selectedDueDate;
  bool _dateValidationError = false;

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _email = widget.email;
    _avatarUrl = widget.avatarUrl;
    _loadPersonalInformation();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _message(String text, {bool success = false}) {
    if (!mounted) return;
    if (success) {
      MomEaseSnackBar.showSuccess(context, message: text);
    } else {
      MomEaseSnackBar.showError(context, message: text);
    }
  }

  Future<void> _loadPersonalInformation() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Please sign in again to view your information.';
        _loading = false;
      });
      debugPrint('[PersonalInfo] Load stopped: no authenticated user.');
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    try {
      debugPrint('[PersonalInfo] STEP 1: Reading account from Supabase.');
      final account = await Supabase.instance.client
          .from('user_accounts')
          .select('full_name, email, phone_number, address, avatar_url')
          .eq('user_id', user.id)
          .maybeSingle();

      if (!mounted) return;
      if (account == null) {
        debugPrint('[PersonalInfo] STEP 1 failed: account record unavailable.');
        setState(() {
          _loadError = 'Your account details could not be found.';
          _loading = false;
        });
        return;
      }

      debugPrint('[PersonalInfo] STEP 2: Reading pregnancy profile.');
      final pregnancy = await Supabase.instance.client
          .from('pregnancy_profiles')
          .select('expected_delivery_date')
          .eq('user_id', user.id)
          .maybeSingle();
      if (pregnancy == null) {
        throw StateError('Pregnancy profile is missing or not readable.');
      }
      final dueDateText = pregnancy['expected_delivery_date']?.toString();
      final parsedDueDate = dueDateText == null
          ? null
          : DateTime.tryParse(dueDateText);

      if (!mounted) return;
      setState(() {
        _selectedDueDate = parsedDueDate;
        final fullName = account['full_name']?.toString().trim() ?? '';
        _name = fullName.isNotEmpty ? fullName : widget.name;
        // Authentication is the source of truth for login email.
        _email = user.email ?? account['email']?.toString() ?? widget.email;
        _phoneController.text = account['phone_number']?.toString() ?? '';
        _addressController.text = account['address']?.toString() ?? '';
        _avatarUrl = account['avatar_url']?.toString() ?? widget.avatarUrl;
        _loading = false;
      });
      debugPrint(
        '[PersonalInfo] STEP 2: Account and pregnancy information loaded.',
      );
    } catch (error, stackTrace) {
      debugPrint('[PersonalInfo] Load failed: $error');
      debugPrintStack(
        label: '[PersonalInfo] Load stack trace',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _loadError = 'Unable to load your details. Please try again.';
        _loading = false;
      });
    }
  }

  // Expected delivery date is an estimate; a typical pregnancy lasts
  // about 280 days (40 weeks), counting from the last menstrual period.
  int? get _estimatedWeek {
    final dueDate = _selectedDueDate;
    if (dueDate == null) return null;
    final today = DateTime.now();
    final todayUtc = DateTime.utc(today.year, today.month, today.day);
    final dueUtc = DateTime.utc(dueDate.year, dueDate.month, dueDate.day);
    final daysPregnant = 280 - dueUtc.difference(todayUtc).inDays;
    if (daysPregnant < 0 || daysPregnant > 294) return null;
    return daysPregnant ~/ 7;
  }

  String? get _estimatedTrimesterValue {
    final week = _estimatedWeek;
    if (week == null) return null;
    if (week < 14) return 'first_trimester';
    if (week < 28) return 'second_trimester';
    return 'third_trimester';
  }

  String get _estimatedTrimesterLabel {
    switch (_estimatedTrimesterValue) {
      case 'first_trimester':
        return 'First Trimester';
      case 'second_trimester':
        return 'Second Trimester';
      case 'third_trimester':
        return 'Third Trimester';
      default:
        return 'Not calculated';
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  String _databaseDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _selectDueDate() async {
    if (_loading || _saving || _uploading) return;
    final today = DateUtils.dateOnly(DateTime.now());
    // Keep the selector close to a medically plausible estimated due date.
    final firstDate = today.subtract(const Duration(days: 14));
    final lastDate = today.add(const Duration(days: 280));
    final selected = _selectedDueDate;
    final initial =
        selected != null &&
            !selected.isBefore(firstDate) &&
            !selected.isAfter(lastDate)
        ? selected
        : today.add(const Duration(days: 140));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'EXPECTED DELIVERY DATE',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _pink,
            onPrimary: Colors.white,
            onSurface: _navy,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDueDate = DateUtils.dateOnly(picked);
      _dateValidationError = false;
    });
    debugPrint('[PersonalInfo] Expected delivery date selected.');
  }

  Widget _pregnancyDateField() {
    final dueDate = _selectedDueDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Expected Delivery Date',
          style: TextStyle(
            color: _navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        InkWell(
          onTap: (_saving || _uploading) ? null : _selectDueDate,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                color: _dateValidationError ? Colors.redAccent : _line,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  color: _grey,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dueDate == null
                        ? 'Choose your expected delivery date'
                        : _formatDate(dueDate),
                    style: TextStyle(
                      color: dueDate == null ? _grey : _navy,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Icon(
                  Icons.edit_calendar_outlined,
                  color: _pink,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (_dateValidationError) ...[
          const SizedBox(height: 7),
          const Text(
            'Please select a valid expected delivery date.',
            style: TextStyle(color: Colors.redAccent, fontSize: 11),
          ),
        ],
        if (dueDate != null && _estimatedWeek != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F7),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.favorite_outline_rounded,
                  color: _pink,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Week ${_estimatedWeek ?? 0}',
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        _estimatedTrimesterLabel,
                        style: const TextStyle(
                          color: _pink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Estimated from your due date (40-week pregnancy). '
            'Your healthcare provider can confirm your pregnancy week.',
            style: TextStyle(color: _grey, fontSize: 11, height: 1.4),
          ),
        ],
      ],
    );
  }

  Future<void> _savePersonalInformation() async {
    if (_loading || _saving || _uploading) return;
    final fieldsValid = _formKey.currentState?.validate() ?? false;
    final dueDate = _selectedDueDate;
    final dateValid = dueDate != null && _estimatedWeek != null;
    setState(() => _dateValidationError = !dateValid);
    if (!fieldsValid || !dateValid) {
      debugPrint(
        '[PersonalInfo] Validation failed: fields=$fieldsValid date=$dateValid',
      );
      _message(
        !dateValid
            ? 'Please choose a valid expected delivery date (estimated Week 0–42).'
            : 'Please correct the highlighted fields.',
      );
      return;
    }

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _message('Your session has expired. Please sign in again.');
      return;
    }

    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();
    setState(() => _saving = true);

    try {
      debugPrint('[PersonalInfo] STEP 3: Updating pregnancy information.');
      final pregnancySaved = await Supabase.instance.client
          .from('pregnancy_profiles')
          .update({
            'expected_delivery_date': _databaseDate(dueDate),
            'pregnancy_stage': _estimatedTrimesterValue,
          })
          .eq('user_id', user.id)
          .select('expected_delivery_date, pregnancy_stage')
          .maybeSingle();
      if (pregnancySaved == null ||
          pregnancySaved['expected_delivery_date']?.toString() !=
              _databaseDate(dueDate) ||
          pregnancySaved['pregnancy_stage']?.toString() !=
              _estimatedTrimesterValue) {
        throw StateError(
          'Pregnancy details were not confirmed by the database.',
        );
      }
      debugPrint('[PersonalInfo] STEP 4: Pregnancy details confirmed.');

      debugPrint('[PersonalInfo] STEP 5: Updating phone and address.');
      final updated = await Supabase.instance.client
          .from('user_accounts')
          .update({
            'phone_number': phone.isEmpty ? null : phone,
            'address': address.isEmpty ? null : address,
          })
          .eq('user_id', user.id)
          .select('phone_number, address')
          .maybeSingle();
      if (updated == null ||
          (updated['phone_number']?.toString() ?? '') != phone ||
          (updated['address']?.toString() ?? '') != address) {
        throw StateError('Contact details were not confirmed by the database.');
      }
      debugPrint('[PersonalInfo] STEP 6: Both database updates confirmed.');

      if (!mounted) return;
      _phoneController.text = updated['phone_number']?.toString() ?? '';
      _addressController.text = updated['address']?.toString() ?? '';
      debugPrint('[PersonalInfo] STEP 6: Database confirmed saved details.');
      _message('Personal information updated successfully.', success: true);
    } catch (error, stackTrace) {
      debugPrint('[PersonalInfo] Save failed: $error');
      debugPrintStack(
        label: '[PersonalInfo] Save stack trace',
        stackTrace: stackTrace,
      );
      _message(
        'Unable to save all changes. Please try again; some details may already be saved.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePhoto() async {
    if (_uploading || _saving || _loading) return;

    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1400,
      );
      if (image == null) {
        debugPrint('[PersonalInfo] Photo selection cancelled.');
        return;
      }

      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        _message('Please sign in again before changing your photo.');
        return;
      }

      setState(() => _uploading = true);
      debugPrint('[PersonalInfo] STEP 5: Uploading profile avatar.');

      final bytes = await image.readAsBytes();
      final extension = _safeImageExtension(image.name);
      final contentType = _contentTypeForExtension(extension);
      final path = '${user.id}/avatar.$extension';
      final storage = Supabase.instance.client.storage.from('profile-avatars');

      await storage.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          upsert: true,
          contentType: contentType,
          cacheControl: '3600',
        ),
      );

      final publicUrl = storage.getPublicUrl(path);
      final refreshedUrl =
          '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

      final savedAccount = await Supabase.instance.client
          .from('user_accounts')
          .update({'avatar_url': refreshedUrl})
          .eq('user_id', user.id)
          .select('avatar_url')
          .maybeSingle();
      if (savedAccount == null) {
        throw StateError('Avatar URL was not saved to user_accounts.');
      }

      if (!mounted) return;
      setState(() => _avatarUrl = savedAccount['avatar_url']?.toString());
      _message('Profile photo updated successfully.', success: true);
      debugPrint('[PersonalInfo] STEP 6: Profile avatar saved successfully.');
    } catch (error, stackTrace) {
      debugPrint('[PersonalInfo] Avatar update failed: $error');
      debugPrintStack(
        label: '[PersonalInfo] Avatar upload stack trace',
        stackTrace: stackTrace,
      );
      _message('Unable to update profile photo. Please try again.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _safeImageExtension(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'png';
    if (lower.endsWith('.webp')) return 'webp';
    return 'jpg';
  }

  String _contentTypeForExtension(String extension) {
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  Widget _avatarFallback() {
    return Container(
      color: const Color(0xFFFCE4F0),
      alignment: Alignment.center,
      child: const Icon(Icons.person_rounded, color: _pink, size: 48),
    );
  }

  Widget _readOnlyField(String label, String value, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.lock_outline_rounded, color: _grey, size: 14),
            const SizedBox(width: 4),
            const Text(
              'Read only',
              style: TextStyle(color: _grey, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F6F8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _line),
          ),
          child: Row(
            children: [
              Icon(icon, color: _grey, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value.isEmpty ? 'Not available' : value,
                  style: const TextStyle(color: _navy, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _editableField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool phone = false,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        TextFormField(
          controller: controller,
          keyboardType: phone
              ? TextInputType.phone
              : TextInputType.streetAddress,
          textInputAction: maxLines > 1
              ? TextInputAction.newline
              : TextInputAction.next,
          maxLines: maxLines,
          maxLength: phone ? 20 : 255,
          validator: (value) {
            final text = (value ?? '').trim();
            if (!phone) {
              if (text.length > 255) {
                return 'Address must be 255 characters or fewer.';
              }
              return null;
            }
            // Optional phone; Malaysian local and +60 formats supported.
            if (text.isEmpty) return null;
            final compact = text.replaceAll(RegExp(r'[\s()-]'), '');
            final local = compact.startsWith('+60')
                ? '0${compact.substring(3)}'
                : compact;
            if (!RegExp(
              r'^0(?:1[0-9]{8,9}|[3-9][0-9]{7,8})$',
            ).hasMatch(local)) {
              return 'Enter a valid Malaysian phone number.';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFAAA3AA), fontSize: 13),
            prefixIcon: Padding(
              padding: EdgeInsets.only(bottom: maxLines > 1 ? 42 : 0),
              child: Icon(icon, color: _grey, size: 20),
            ),
            filled: true,
            fillColor: Colors.white,
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _pink, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Personal Information',
      child: _loading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 70),
                child: CircularProgressIndicator(color: _pink),
              ),
            )
          : _loadError != null
          ? Column(
              children: [
                const SizedBox(height: 50),
                const Icon(Icons.error_outline, color: _pink, size: 44),
                const SizedBox(height: 12),
                Text(_loadError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _loadPersonalInformation,
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Try Again'),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 98,
                          height: 98,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFF7BFD9),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                                ? Image.network(
                                    _avatarUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        _avatarFallback(),
                                  )
                                : _avatarFallback(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: (_uploading || _saving)
                              ? null
                              : _changePhoto,
                          icon: _uploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _uploading ? 'Uploading...' : 'Change Photo',
                          ),
                          style: TextButton.styleFrom(foregroundColor: _pink),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'My Personal Information',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _navy,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'View your account details and update\nyour contact information.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _grey,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFCFD),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFF0E7EC)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _readOnlyField(
                          'Full Name',
                          _name,
                          Icons.person_outline,
                        ),
                        const SizedBox(height: 18),
                        _readOnlyField(
                          'Email Address',
                          _email,
                          Icons.email_outlined,
                        ),
                        const SizedBox(height: 18),
                        _editableField(
                          label: 'Phone Number',
                          hint: 'Enter your phone number',
                          icon: Icons.phone_outlined,
                          controller: _phoneController,
                          phone: true,
                        ),
                        const SizedBox(height: 18),
                        _editableField(
                          label: 'Address',
                          hint: 'Enter your address',
                          icon: Icons.location_on_outlined,
                          controller: _addressController,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 18),
                        _pregnancyDateField(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: AppStyles.primaryButtonDecoration().copyWith(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ElevatedButton(
                        onPressed: (_saving || _uploading)
                            ? null
                            : _savePersonalInformation,
                        style: AppStyles.primaryButtonStyle().copyWith(
                          shape: WidgetStatePropertyAll(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Save Changes',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Your contact and pregnancy details are saved to your MomEase account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _grey, fontSize: 11, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ============================================================
// ACCOUNT SECURITY - MOMEASE
// ============================================================
class _AccountSecurityPage extends StatefulWidget {
  const _AccountSecurityPage();

  @override
  State<_AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<_AccountSecurityPage> {
  final bool _busy = false;

  Future<void> _openChangePassword() async {
    debugPrint('[AccountSecurity] Opening change password page');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const _ChangePasswordPage()),
    );
  }

  Future<void> _openDeleteAccount() async {
    debugPrint('[AccountSecurity] Opening delete account page');
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _DeleteAccountPage()));
  }

  Widget _securityTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool destructive = false,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppStyles.cardRadius),
      child: InkWell(
        onTap: _busy ? null : onTap,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppStyles.cardRadius),
            border: Border.all(
              color: const Color(0xFF17214A).withValues(alpha: 0.18),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: destructive
                      ? const Color(0xFFFFEEEE)
                      : AppStyles.softPurpleBackground,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: destructive
                      ? const Color(0xFFB42335)
                      : AppStyles.purple,
                  size: 22,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppStyles.reviewCardTitle.copyWith(
                        fontSize: 13,
                        color: destructive
                            ? const Color(0xFFB42335)
                            : AppStyles.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppStyles.helperText.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppStyles.hintGrey,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Account Security',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: const BoxDecoration(
                    color: AppStyles.softPinkBackground,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    color: AppStyles.pink,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  'Privacy & Protection',
                  style: AppStyles.sectionTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  'Manage your password and keep your account secure.',
                  textAlign: TextAlign.center,
                  style: AppStyles.pageSubtitle.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Login & Security',
            style: AppStyles.sectionTitle.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 12),
          _securityTile(
            icon: Icons.lock_outline_rounded,
            title: 'Change Password',
            subtitle: 'Update your login password',
            onTap: _openChangePassword,
          ),
          const SizedBox(height: 18),
          Text(
            'Account Management',
            style: AppStyles.sectionTitle.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 12),
          _securityTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete Account',
            subtitle: 'Permanently delete your MomEase account',
            destructive: true,
            onTap: _openDeleteAccount,
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordPage extends StatefulWidget {
  const _ChangePasswordPage();
  @override
  State<_ChangePasswordPage> createState() => _ChangePasswordPageState();
}

// Subtle navy outlines match the page title and Health Records cards.
InputDecoration _securityInputDecoration(InputDecoration decoration) {
  const normal = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(15)),
    borderSide: BorderSide(color: Color(0x4D17214A), width: 0.9),
  );
  const focused = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(15)),
    borderSide: BorderSide(color: Color(0xFF17214A), width: 1.4),
  );
  return decoration.copyWith(
    filled: true,
    fillColor: Colors.white,
    border: normal,
    enabledBorder: normal,
    disabledBorder: normal,
    focusedBorder: focused,
    errorBorder: normal.copyWith(
      borderSide: const BorderSide(color: Color(0xFFB42335)),
    ),
    focusedErrorBorder: focused.copyWith(
      borderSide: const BorderSide(color: Color(0xFFB42335), width: 1.4),
    ),
  );
}

class _ChangePasswordPageState extends State<_ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _showCurrent = false;
  bool _showNext = false;
  bool _showConfirm = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller,
    bool visible,
    VoidCallback toggle, {
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      enableSuggestions: false,
      autocorrect: false,
      style: AppStyles.inputText,
      validator: validator,
      decoration: _securityInputDecoration(
        AppStyles.inputDecoration(
          hintText: label,
          prefixIcon: Icons.lock_outline_rounded,
          suffixIcon: IconButton(
            onPressed: toggle,
            icon: Icon(
              visible
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: AppStyles.navy,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    final email = user?.email;
    if (email == null || email.isEmpty) {
      MomEaseSnackBar.showError(
        context,
        message: 'Password change requires an email/password account.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      // Reauthenticate before changing credentials. Never log passwords.
      await auth.signInWithPassword(email: email, password: _current.text);
      await auth.updateUser(UserAttributes(password: _next.text));
      _current.clear();
      _next.clear();
      _confirm.clear();
      if (!mounted) return;
      await MomEaseSuccessDialog.show(
        context,
        title: 'Success!',
        message: 'Your password has been changed successfully.',
      );
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (!mounted) return;
      MomEaseSnackBar.showError(
        context,
        message: e.message.toLowerCase().contains('invalid login')
            ? 'Your current password is incorrect.'
            : 'Unable to change password: ${e.message}',
      );
    } catch (_) {
      if (!mounted) return;
      await MomEaseErrorDialog.show(
        context,
        message: 'Unable to change your password. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Change Password',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 0),
            Text('Protect your account', style: AppStyles.sectionTitle),
            const SizedBox(height: 8),
            Text(
              'Enter your current password before choosing a new one.',
              style: AppStyles.pageSubtitle.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 22),
            Text('Current Password', style: AppStyles.inputLabel),
            const SizedBox(height: 8),
            _field(
              'Current Password',
              _current,
              _showCurrent,
              () => setState(() => _showCurrent = !_showCurrent),
              validator: (v) => (v == null || v.isEmpty)
                  ? 'Enter your current password.'
                  : null,
            ),
            const SizedBox(height: 18),
            Text('New Password', style: AppStyles.inputLabel),
            const SizedBox(height: 8),
            _field(
              'New Password',
              _next,
              _showNext,
              () => setState(() => _showNext = !_showNext),
              validator: (v) {
                if (v == null || v.length < 8) {
                  return 'Use at least 8 characters.';
                }
                if (v == _current.text) return 'Choose a different password.';
                return null;
              },
            ),
            const SizedBox(height: 18),
            Text('Confirm New Password', style: AppStyles.inputLabel),
            const SizedBox(height: 8),
            _field(
              'Confirm New Password',
              _confirm,
              _showConfirm,
              () => setState(() => _showConfirm = !_showConfirm),
              validator: (v) =>
                  v != _next.text ? 'New passwords do not match.' : null,
            ),
            const SizedBox(height: 28),
            _MomEaseSecurityPrimaryButton(
              label: _busy ? 'Updating...' : 'Update Password',
              busy: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteAccountPage extends StatefulWidget {
  const _DeleteAccountPage();
  @override
  State<_DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<_DeleteAccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      MomEaseSnackBar.showError(
        context,
        message: 'Enter your password and type DELETE to confirm.',
      );
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Delete Account?', style: AppStyles.sectionTitle),
        content: Text(
          'This action is permanent. Your account and associated data may be deleted. Continue?',
          style: AppStyles.inputText.copyWith(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppStyles.navy),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFB42335)),
            ),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final client = Supabase.instance.client;
    final email = client.auth.currentUser?.email;
    if (email == null) {
      MomEaseSnackBar.showError(
        context,
        message: 'This action requires an email/password account.',
      );
      return;
    }
    setState(() => _busy = true);
    debugPrint('[AccountSecurity] Starting verified account deletion');
    try {
      await client.auth.signInWithPassword(
        email: email,
        password: _password.text,
      );
      // Secure Edge Function validates the JWT and uses its own server-side
      // service-role key. Never include a service-role key in Flutter.
      final response = await client.functions.invoke(
        'delete-my-account',
        body: <String, dynamic>{'confirmation': 'DELETE'},
      );
      if (response.status < 200 || response.status >= 300) {
        throw StateError('Account deletion failed (${response.status}).');
      }
      if (!mounted) return;
      await MomEaseSuccessDialog.show(
        context,
        title: 'Account Deleted',
        message: 'Your MomEase account has been deleted.',
      );
      await client.auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      MomEaseSnackBar.showError(
        context,
        message: e.message.toLowerCase().contains('invalid login')
            ? 'Incorrect password.'
            : 'Unable to verify your password.',
      );
    } catch (e) {
      debugPrint('[AccountSecurity] Delete request failed: $e');
      if (!mounted) return;
      await MomEaseErrorDialog.show(
        context,
        message:
            'Account deletion could not be completed. Please try again or contact support.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Delete Account',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFEEEE),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  size: 35,
                  color: Color(0xFFB42335),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text('Delete your account', style: AppStyles.sectionTitle),
            ),
            const SizedBox(height: 12),
            Text(
              'Deleting your account is permanent. Please make sure you want to proceed.',
              textAlign: TextAlign.center,
              style: AppStyles.pageSubtitle.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 18),
            Text('Current Password', style: AppStyles.inputLabel),
            const SizedBox(height: 8),
            TextFormField(
              validator: (value) => (value == null || value.isEmpty)
                  ? 'Enter your current password.'
                  : null,
              controller: _password,
              obscureText: !_showPassword,
              enableSuggestions: false,
              autocorrect: false,
              style: AppStyles.inputText,
              decoration: _securityInputDecoration(
                AppStyles.inputDecoration(
                  hintText: 'Enter your password',
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppStyles.navy,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Type DELETE to confirm', style: AppStyles.inputLabel),
            const SizedBox(height: 8),
            TextFormField(
              validator: (value) => value?.trim() == 'DELETE'
                  ? null
                  : 'Type DELETE exactly to confirm.',
              controller: _confirmation,
              style: AppStyles.inputText,
              decoration: _securityInputDecoration(
                AppStyles.inputDecoration(
                  hintText: 'DELETE',
                  prefixIcon: Icons.warning_amber_rounded,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: AppStyles.primaryButtonHeight,
              child: ElevatedButton(
                onPressed: _busy ? null : _delete,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB42335),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Delete Account',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MomEaseSecurityPrimaryButton extends StatelessWidget {
  const _MomEaseSecurityPrimaryButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration().copyWith(
          borderRadius: BorderRadius.circular(12),
        ),
        child: ElevatedButton(
          onPressed: busy ? null : onPressed,
          style: AppStyles.primaryButtonStyle().copyWith(
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(label, style: AppStyles.primaryButtonText),
        ),
      ),
    );
  }
}

// ============================================================
// NOTIFICATION SETTINGS
// ============================================================
class _NotificationSettingsPage extends StatefulWidget {
  const _NotificationSettingsPage();

  @override
  State<_NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<_NotificationSettingsPage> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _pink = Color(0xFFD91C78);

  // UI-only state. No notification delivery or persistence is enabled yet.
  bool _booking = true;
  bool _health = true;
  bool _community = true;
  bool _caregiver = true;

  Widget _notificationOption({
    required String title,
    required String description,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF2E8EF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: _grey,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFFF35A9D),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFE8E6EB),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }

  void _changePreference(String preference, bool value, VoidCallback update) {
    if (!mounted) return;
    setState(update);
    debugPrint(
      '[NotificationSettings] $preference toggled: $value (local UI only)',
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Notification Settings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Notification header, styled consistently with Account Security.
          const SizedBox(height: 12),
          Center(
            child: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: const BoxDecoration(
                    color: AppStyles.softPinkBackground,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: AppStyles.pink,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Manage your notifications',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _navy,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  "Choose the notifications you'd like to receive.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _grey, fontSize: 13, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6FA),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF7E7F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      color: _pink,
                      size: 21,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Notification Types',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _notificationOption(
                  title: 'Booking Reminders',
                  description: 'Upcoming bookings and appointments',
                  value: _booking,
                  onChanged: (value) => _changePreference(
                    'Booking Reminders',
                    value,
                    () => _booking = value,
                  ),
                ),
                const SizedBox(height: 10),
                _notificationOption(
                  title: 'Health Reminders',
                  description: 'Pregnancy checkups, vitamins and water intake',
                  value: _health,
                  onChanged: (value) => _changePreference(
                    'Health Reminders',
                    value,
                    () => _health = value,
                  ),
                ),
                const SizedBox(height: 10),
                _notificationOption(
                  title: 'Community Replies',
                  description: 'Replies to your community posts',
                  value: _community,
                  onChanged: (value) => _changePreference(
                    'Community Replies',
                    value,
                    () => _community = value,
                  ),
                ),
                const SizedBox(height: 10),
                _notificationOption(
                  title: 'Caregiver Messages',
                  description: 'Messages from your linked caregiver',
                  value: _caregiver,
                  onChanged: (value) => _changePreference(
                    'Caregiver Messages',
                    value,
                    () => _caregiver = value,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          SizedBox(
            width: double.infinity,
            height: AppStyles.primaryButtonHeight,
            child: DecoratedBox(
              decoration: AppStyles.primaryButtonDecoration(),
              child: ElevatedButton(
                onPressed: () {
                  // Placeholder until a real persistence API is connected.
                  // Intentionally does not claim settings were saved.
                  debugPrint(
                    '[NotificationSettings] Save Preferences tapped; persistence not implemented.',
                  );
                },
                style: AppStyles.primaryButtonStyle(),
                child: Text(
                  'Save Preferences',
                  style: AppStyles.primaryButtonText,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HELP & SUPPORT — Columbia Asia directory from Supabase
// ============================================================
class _HelpSupportPage extends StatefulWidget {
  const _HelpSupportPage();

  @override
  State<_HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<_HelpSupportPage> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _grey = Color(0xFF8B8793);
  static const String _supportEmail = 'momease921@gmail.com';

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _branches = [];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _sortingNearest = false;
  bool _nearestEnabled = false;
  String? _nearestNotice;
  final Map<int, double> _distancesKm = {};
  final Map<int, geo.Location?> _coordinateCache = {};

  List<Map<String, dynamic>> get _visibleBranches {
    final query = _searchQuery.trim().toLowerCase();
    final result = _branches.where((branch) {
      if (query.isEmpty) return true;
      return [
        'hospital_name',
        'state',
        'city',
        'address',
      ].any((key) => _value(branch, key).toLowerCase().contains(query));
    }).toList();
    if (_nearestEnabled) {
      result.sort((a, b) {
        final da = _distancesKm[(a['id'] as num).toInt()];
        final db = _distancesKm[(b['id'] as num).toInt()];
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    }
    return result;
  }

  Future<void> _sortByNearest() async {
    if (_sortingNearest) return;
    debugPrint('[HelpSupport] Nearest sort toggled.');
    if (_nearestEnabled) {
      setState(() {
        _nearestEnabled = false;
        _nearestNotice = null;
      });
      return;
    }
    setState(() {
      _sortingNearest = true;
      _nearestNotice = null;
    });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw StateError('Turn on Location Services to sort by nearest.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location permission is required to sort by nearest.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final distances = <int, double>{};
      for (final branch in _branches) {
        final id = (branch['id'] as num).toInt();
        geo.Location? location;
        if (_coordinateCache.containsKey(id)) {
          location = _coordinateCache[id];
        } else {
          final address = _value(branch, 'address');
          if (address.isNotEmpty) {
            try {
              final locations = await geo.Geocoding()
                  .locationFromAddress('$address, Malaysia')
                  .timeout(const Duration(seconds: 8));
              location = locations.isEmpty ? null : locations.first;
            } catch (error) {
              debugPrint('[HelpSupport] Geocoding failed for $id: $error');
            }
          }
          _coordinateCache[id] = location;
        }
        if (location != null) {
          distances[id] =
              Geolocator.distanceBetween(
                position.latitude,
                position.longitude,
                location.latitude,
                location.longitude,
              ) /
              1000.0;
        }
      }
      debugPrint(
        '[HelpSupport] Calculated distances for ${distances.length} branches.',
      );
      if (distances.isEmpty) {
        throw StateError('Unable to locate hospitals. Please try again later.');
      }
      if (!mounted) return;
      setState(() {
        _distancesKm
          ..clear()
          ..addAll(distances);
        _nearestEnabled = true;
        if (distances.length < _branches.length) {
          _nearestNotice =
              'Some hospital locations could not be resolved and appear last.';
        }
      });
    } catch (error, stackTrace) {
      debugPrint('[HelpSupport] Nearest sort failed: $error');
      debugPrintStack(
        label: '[HelpSupport] Nearest sort stack',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not get your location. Check permissions and try again.';
      setState(() => _nearestNotice = message);
    } finally {
      if (mounted) setState(() => _sortingNearest = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      debugPrint('[HelpSupport] Fetching active hospital branches.');
      final response = await Supabase.instance.client
          .from('hospital_branches')
          .select(
            'id,hospital_name,state,city,address,phone_number,email,maps_url',
          )
          .eq('is_active', true)
          .order('state')
          .order('hospital_name')
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() {
        _branches = (response as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        _loading = false;
      });
      debugPrint('[HelpSupport] Loaded ${_branches.length} branches.');
    } catch (error, stackTrace) {
      debugPrint('[HelpSupport] Branch load failed: $error');
      debugPrintStack(
        label: '[HelpSupport] Load stack',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _error =
            'Unable to load hospital branches. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _openLink(Uri uri) async {
    try {
      debugPrint('[HelpSupport] Opening external action: ${uri.scheme}');
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('No application available');
    } catch (error) {
      debugPrint('[HelpSupport] External action failed: $error');
      if (!mounted) return;
      MomEaseSnackBar.showError(
        context,
        message: 'Unable to open this action on your device.',
      );
    }
  }

  String _value(Map<String, dynamic> branch, String key) =>
      branch[key]?.toString().trim() ?? '';

  Widget _contactTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: Material(
        color: const Color(0xFFFFF3F8),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            constraints: const BoxConstraints(minHeight: 116),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFF8DEEB)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: _pink, size: 26),
                const SizedBox(height: 9),
                Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _grey,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _branchCard(Map<String, dynamic> branch) {
    final name = _value(branch, 'hospital_name');
    final address = _value(branch, 'address');
    final phone = _value(branch, 'phone_number');
    final email = _value(branch, 'email');
    final maps = _value(branch, 'maps_url');
    final state = _value(branch, 'state');
    final city = _value(branch, 'city');
    final id = (branch['id'] as num).toInt();
    final distance = _distancesKm[id];

    Widget action(IconData icon, String label, VoidCallback callback) {
      return OutlinedButton.icon(
        onPressed: callback,
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          foregroundColor: _navy,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          minimumSize: const Size(0, 38),
          tapTargetSize: MaterialTapTargetSize.padded,
          side: const BorderSide(color: Color(0xFFE7E8EF)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: Icon(icon, size: 15, color: _pink),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFECECF1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEFF6),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.local_hospital_outlined,
                  size: 19,
                  color: _pink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        city,
                        state,
                      ].where((part) => part.isNotEmpty).toSet().join(' · '),
                      style: const TextStyle(
                        color: _pink,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_nearestEnabled && distance != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '${distance.toStringAsFixed(1)} km',
                    style: const TextStyle(
                      color: _pink,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 15, color: _grey),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    address,
                    style: const TextStyle(
                      color: _grey,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                const Icon(Icons.call_outlined, size: 15, color: _grey),
                const SizedBox(width: 7),
                Expanded(
                  child: SelectableText(
                    phone,
                    style: const TextStyle(color: _navy, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
          if (email.isNotEmpty) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                const Icon(Icons.mail_outline_rounded, size: 15, color: _grey),
                const SizedBox(width: 7),
                Expanded(
                  child: SelectableText(
                    email,
                    style: const TextStyle(color: _grey, fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF0EFF3)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 3,
            children: [
              if (phone.isNotEmpty)
                action(Icons.call_outlined, 'Call', () {
                  debugPrint('[HelpSupport] Call tapped for branch $id');
                  _openLink(Uri(scheme: 'tel', path: phone));
                }),
              if (email.isNotEmpty)
                action(Icons.mail_outline_rounded, 'Email', () {
                  debugPrint('[HelpSupport] Email tapped for branch $id');
                  _openLink(Uri(scheme: 'mailto', path: email));
                }),
              if (maps.isNotEmpty)
                action(Icons.directions_outlined, 'Directions', () {
                  debugPrint('[HelpSupport] Directions tapped for branch $id');
                  final uri = Uri.tryParse(maps);
                  if (uri != null &&
                      uri.scheme == 'https' &&
                      (uri.host == 'www.google.com' ||
                          uri.host == 'google.com' ||
                          uri.host == 'maps.google.com' ||
                          uri.host == 'maps.app.goo.gl')) {
                    _openLink(uri);
                  } else {
                    MomEaseSnackBar.showError(
                      context,
                      message: 'Invalid directions link.',
                    );
                  }
                }),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Help & Support',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How can we help?',
            style: TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'For MomEase account or technical support, contact our team below.',
            style: TextStyle(color: _grey, fontSize: 11, height: 1.5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _contactTile(
                icon: Icons.call_outlined,
                title: 'Call Us',
                subtitle: 'Support number not available yet',
                onTap: null,
              ),
              const SizedBox(width: 12),
              _contactTile(
                icon: Icons.email_outlined,
                title: 'Email Us',
                subtitle: _supportEmail,
                onTap: () =>
                    _openLink(Uri(scheme: 'mailto', path: _supportEmail)),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Our Hospital Branches',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh hospitals',
                onPressed: _loading ? null : _loadBranches,
                icon: const Icon(Icons.refresh_rounded, color: _pink),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Columbia Asia hospital contact directory',
            style: TextStyle(color: _grey, fontSize: 11),
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 310;
              final search = SizedBox(
                height: 44,
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 12.5, color: _navy),
                  onChanged: (value) {
                    setState(() => _searchQuery = value);
                    debugPrint(
                      '[HelpSupport] Search updated (length: ${value.length}).',
                    );
                  },
                  decoration: InputDecoration(
                    hintText: 'Search hospitals...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: _grey),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: _grey,
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 39),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                              debugPrint('[HelpSupport] Search cleared.');
                            },
                          ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 9,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFAFAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(color: Color(0xFFE9E9EF)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(color: Color(0xFFE9E9EF)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(color: _pink, width: 1.2),
                    ),
                  ),
                ),
              );
              final sort = SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _loading || _sortingNearest
                      ? null
                      : _sortByNearest,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _nearestEnabled ? _pink : _navy,
                    backgroundColor: _nearestEnabled
                        ? const Color(0xFFFFF0F7)
                        : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: BorderSide(
                      color: _nearestEnabled
                          ? const Color(0xFFF2BED6)
                          : const Color(0xFFE9E9EF),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: _sortingNearest
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _nearestEnabled
                              ? Icons.check_rounded
                              : Icons.near_me_outlined,
                          size: 16,
                        ),
                  label: Text(
                    _sortingNearest
                        ? 'Finding'
                        : _nearestEnabled
                        ? 'Nearest'
                        : 'Nearest',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [search, const SizedBox(height: 8), sort],
                );
              }
              return Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 8),
                  sort,
                ],
              );
            },
          ),
          const SizedBox(height: 7),
          if (_nearestEnabled)
            const Text(
              'Distances are approximate straight-line estimates.',
              style: TextStyle(fontSize: 10, color: _grey),
            ),
          if (_nearestNotice != null) ...[
            const SizedBox(height: 5),
            Text(
              _nearestNotice!,
              style: const TextStyle(color: _grey, fontSize: 11, height: 1.4),
            ),
          ],
          const SizedBox(height: 15),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: _pink),
              ),
            )
          else if (_error != null)
            Column(
              children: [
                Text(
                  _error!,
                  style: const TextStyle(color: _grey, fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _loadBranches,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            )
          else if (_branches.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No hospital branches available.',
                style: TextStyle(color: _grey, fontSize: 12),
              ),
            )
          else if (_visibleBranches.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No hospitals match your search.',
                style: TextStyle(color: _grey, fontSize: 12),
              ),
            )
          else
            ..._visibleBranches.map(_branchCard),
          const SizedBox(height: 15),
          const Center(
            child: Icon(Icons.support_agent_rounded, color: _pink, size: 37),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'We are here to support your journey.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
