import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/clinic_admin_bottom_nav.dart';
import '../admin/partnership_application_detail_screen.dart';
import '../admin/partnership_applications_screen.dart';
import '../auth/login_screen.dart';
import '../doctor/doctor_screen.dart';
import '../admin/admin_users_screen.dart';
import '../admin/doctor_schedule_screen.dart';
import '../admin/admin_reporting_screen.dart';

class ClinicAdminHomeScreen extends StatefulWidget {
  const ClinicAdminHomeScreen({super.key});

  @override
  State<ClinicAdminHomeScreen> createState() => _ClinicAdminHomeScreenState();
}

class _ClinicAdminHomeScreenState extends State<ClinicAdminHomeScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _applications = <Map<String, dynamic>>[];
  int? _pregnantCount;
  int? _doctorCount;

  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _titleColor = Color(0xFF171717);
  static const Color _sectionColor = Color(0xFF282228);
  static const Color _subtitleColor = Color(0xFF6F6A72);
  static const Color _borderColor = Color(0xFFF0EDF0);

  @override
  void initState() {
    super.initState();

    debugPrint('[ClinicAdminHomeScreen] Initialising Clinic Admin dashboard.');

    _loadDashboard();
  }

  // ==========================================================================
  // LOAD DASHBOARD
  // ==========================================================================

  Future<void> _loadDashboard({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    debugPrint('[ClinicAdminHomeScreen] Loading partnership applications...');

    try {
      final List<dynamic> response = await _supabase
          .from('partnership_applications')
          .select()
          .order('applied_at', ascending: false);

      final List<Map<String, dynamic>> applications = response
          .map((dynamic item) => Map<String, dynamic>.from(item as Map))
          .toList();

      // Counts are fetched separately so a permissions failure does not
      // prevent the partnership dashboard from loading.
      int? pregnantCount;
      int? doctorCount;
      try {
        final counts = await Future.wait([
          _supabase.from('user_accounts').count(CountOption.exact).eq('role', 'pregnant_woman'),
          _supabase.from('user_accounts').count(CountOption.exact).eq('role', 'doctor'),
        ]);
        pregnantCount = counts[0];
        doctorCount = counts[1];
      } catch (error) {
        debugPrint('[ClinicAdminHomeScreen] event=user_counts_failed type=${error.runtimeType}');
      }
      if (!mounted) {
        return;
      }

      setState(() {
        _pregnantCount = pregnantCount;
        _doctorCount = doctorCount;
        _applications = applications;
        _isLoading = false;
        _errorMessage = null;
      });

      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Partnership applications loaded. '
        'Total: ${applications.length}, '
        'Pending: $_pendingApplicationCount',
      );
    } on PostgrestException catch (error, stackTrace) {
      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Supabase error while loading dashboard: '
        '${error.message}',
      );

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load partnership applications.';
      });
    } catch (error, stackTrace) {
      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Unexpected dashboard error: $error',
      );

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Something went wrong while loading the dashboard.';
      });
    }
  }

  // ==========================================================================
  // APPLICATION DATA
  // ==========================================================================

  List<Map<String, dynamic>> get _pendingApplications {
    return _applications.where((Map<String, dynamic> application) {
      final String status =
          application['status']?.toString().toLowerCase().trim() ?? '';

      return status == 'pending';
    }).toList();
  }

  int get _pendingApplicationCount {
    return _pendingApplications.length;
  }

  // ==========================================================================
  // NAVIGATION
  // ==========================================================================

  void _openPartnershipApplications() {
    debugPrint(
      '[ClinicAdminHomeScreen] '
      'Opening Partnership Applications screen.',
    );

    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) {
              return const PartnershipApplicationsScreen();
            },
          ),
        )
        .then((_) {
          if (!mounted) {
            return;
          }

          debugPrint(
            '[ClinicAdminHomeScreen] '
            'Returned from Partnership Applications screen.',
          );

          _loadDashboard(showLoading: false);
        });
  }

  void _openDoctorManagement() {
    debugPrint('[ClinicAdminHomeScreen] Opening Doctor Management screen.');

    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => const ClinicAdminDoctorScreen(),
          ),
        )
        .then((_) {
          if (!mounted) return;
          debugPrint(
            '[ClinicAdminHomeScreen] Returned from Doctor Management screen.',
          );
          _loadDashboard(showLoading: false);
        });
  }

  void _openApplicationDetail(Map<String, dynamic> application) {
    debugPrint(
      '[ClinicAdminHomeScreen] '
      'Opening partnership application detail. '
      'Application ID: ${application['application_id']}',
    );

    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) {
              return PartnershipApplicationDetailScreen(
                application: application,
              );
            },
          ),
        )
        .then((_) {
          if (!mounted) {
            return;
          }

          debugPrint(
            '[ClinicAdminHomeScreen] '
            'Returned from Application Detail screen.',
          );

          _loadDashboard(showLoading: false);
        });
  }

  void _onUsersSelected() {
    debugPrint('[ClinicAdminHomeScreen] event=users_opened');
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AdminUsersScreen()),
    ).then((_) {
      if (mounted) _loadDashboard(showLoading: false);
    });
  }

  void _onServicesSelected() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminScheduleServicesScreen()));
  }

  void _onHomeSelected() {
    debugPrint(
      '[ClinicAdminHomeScreen] '
      'Home navigation selected. '
      'Already on Clinic Admin Home.',
    );
  }

  void _onReportsSelected() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const AdminReportingScreen(),
    ));
  }

  Future<void> _logout() async {
    debugPrint(
      '[ClinicAdminHomeScreen] '
      'Logout requested.',
    );

    final bool? shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: const Text(
            'Are you sure you want to logout from MomEase?',
            style: TextStyle(color: Color(0xFF6F6A72)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF6F6A72),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _darkPink,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text(
                'Logout',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) {
      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Logout cancelled.',
      );
      return;
    }

    try {
      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Signing out from Supabase...',
      );

      await _supabase.auth.signOut();

      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Logout successful.',
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return const LoginScreen();
          },
        ),
        (Route<dynamic> route) => false,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ClinicAdminHomeScreen] '
        'Logout failed: $error',
      );

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to logout. Please try again.')),
      );
    }
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double screenWidth = constraints.maxWidth;

                  final double horizontalPadding = (screenWidth * 0.05).clamp(
                    16.0,
                    22.0,
                  );

                  return _buildHomeView(horizontalPadding: horizontalPadding);
                },
              ),
            ),

            ClinicAdminBottomNav(
              selectedIndex: 2,
              onUsersTap: _onUsersSelected,
              onServicesTap: _onServicesSelected,
              onHomeTap: _onHomeSelected,
              onPartnershipsTap: _openPartnershipApplications,
              onReportsTap: _onReportsSelected,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // HOME
  // ==========================================================================

  Widget _buildHomeView({required double horizontalPadding}) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compactHeight = constraints.maxHeight < 650;

        final double topPadding = compactHeight ? 10.0 : 14.0;

        final double headerGap = compactHeight ? 11.0 : 14.0;

        final double overviewToRecentGap = compactHeight ? 17.0 : 22.0;

        return Align(
          alignment: Alignment.topCenter,
          child: RefreshIndicator(
            color: _darkPink,
            onRefresh: () => _loadDashboard(showLoading: false),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                topPadding,
                horizontalPadding,
                18,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),

                      SizedBox(height: headerGap),

                      _buildDivider(),

                      SizedBox(height: headerGap),

                      _buildSectionTitle('System Overview'),

                      SizedBox(height: compactHeight ? 11.0 : 14.0),

                      _buildSystemOverview(),
                      SizedBox(height: overviewToRecentGap),

                      _buildRecentActivitiesHeader(),

                      SizedBox(height: compactHeight ? 11.0 : 14.0),

                      _buildRecentActivities(),

                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================================================
  // HEADER
  // ==========================================================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome, Admin',
                style: TextStyle(
                  color: _titleColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Clinic Administrator',
                style: TextStyle(
                  color: _subtitleColor,
                  fontSize: 12,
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

  Widget _buildNotificationButton() {
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        padding: EdgeInsets.zero,
        splashRadius: 20,
        onPressed: () {
          debugPrint(
            '[ClinicAdminHomeScreen] '
            'Notification button pressed.',
          );
        },
        icon: const Icon(
          Icons.notifications_none_rounded,
          color: _darkPink,
          size: 23,
        ),
      ),
    );
  }

  Widget _buildProfileButton() {
    return PopupMenuButton<String>(
      tooltip: 'Profile',
      offset: const Offset(0, 42),
      color: Colors.white,
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onOpened: () {
        debugPrint(
          '[ClinicAdminHomeScreen] '
          'Profile menu opened.',
        );
      },
      onSelected: (String value) {
        debugPrint(
          '[ClinicAdminHomeScreen] '
          'Profile menu selected: $value',
        );

        if (value == 'logout') {
          _logout();
        }
      },
      itemBuilder: (BuildContext context) {
        return <PopupMenuEntry<String>>[
          const PopupMenuItem<String>(
            value: 'logout',
            child: Row(
              children: [
                Icon(Icons.logout_rounded, color: _darkPink, size: 20),
                SizedBox(width: 10),
                Text(
                  'Logout',
                  style: TextStyle(
                    color: Color(0xFF282228),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ];
      },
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
    return Container(height: 1, color: _borderColor);
  }

  // ==========================================================================
  // SECTION TITLE
  // ==========================================================================

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: _sectionColor,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        height: 1.1,
      ),
    );
  }

  // ==========================================================================
  // SYSTEM OVERVIEW
  // ==========================================================================

  Widget _buildSystemOverview() {
    if (_isLoading) {
      return _buildOverviewLoading();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 10;

        final double cardWidth = (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _buildOverviewCard(
                title: 'Pregnant Women',
                value: _pregnantCount?.toString() ?? '—',
                icon: Icons.pregnant_woman_rounded,
                iconColor: const Color(0xFFD86BA5),
                background: const Color(0xFFF8E7F1),
              ),
            ),

            SizedBox(
              width: cardWidth,
              child: _buildOverviewCard(
                title: 'Doctors',
                value: _doctorCount?.toString() ?? '—',
                icon: Icons.medical_services_outlined,
                iconColor: const Color(0xFF9569C9),
                background: const Color(0xFFF0E7F8),
                onTap: () => _openDoctorManagement(),
                onAdd: () => _openDoctorManagement(),
              ),
            ),

            SizedBox(
              width: cardWidth,
              child: _buildOverviewCard(
                title: 'Bookings',
                value: '—',
                icon: Icons.calendar_month_outlined,
                iconColor: const Color(0xFF77A78A),
                background: const Color(0xFFEAF5EE),
              ),
            ),

            SizedBox(
              width: cardWidth,
              child: _buildOverviewCard(
                title: 'Pending Partnerships',
                value: '$_pendingApplicationCount',
                icon: Icons.handshake_outlined,
                iconColor: _darkPink,
                valueColor: _pendingApplicationCount > 0
                    ? const Color(0xFFD71920)
                    : _sectionColor,
                background: const Color(0xFFFFE8F1),
                onTap: _openPartnershipApplications,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOverviewLoading() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 9;

        final double width = (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,
          runSpacing: 9,
          children: List<Widget>.generate(4, (int index) {
            return Container(
              width: width,
              height: 108,
              decoration: BoxDecoration(
                color: const Color(0xFFFAF8FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor),
              ),
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _darkPink,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildOverviewCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color background,
    Color valueColor = _sectionColor,
    VoidCallback? onTap,
    VoidCallback? onAdd,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 108,
          padding: const EdgeInsets.fromLTRB(14, 13, 13, 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 16),
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 34),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF625B63),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ),

                  const Spacer(),

                  Text(
                    value,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ],
              ),
              if (onAdd != null)
                Positioned(
                  right: -8,
                  bottom: -8,
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Manage Doctors',
                      onPressed: onAdd,
                      icon: Container(width: 19, height: 19, decoration: BoxDecoration(color: background, shape: BoxShape.circle), alignment: Alignment.center, child: Icon(Icons.add_rounded, color: iconColor, size: 13)),
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // RECENT ACTIVITIES
  // ==========================================================================

  Widget _buildRecentActivitiesHeader() {
    return Row(
      children: [
        Expanded(child: _buildSectionTitle('Recent Activities')),

        GestureDetector(
          onTap: _openPartnershipApplications,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 5),
            child: Text(
              'View All',
              style: TextStyle(
                color: _darkPink,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentActivities() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 25),
          child: CircularProgressIndicator(strokeWidth: 2.2, color: _darkPink),
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorCard();
    }

    if (_applications.isEmpty) {
      return _buildEmptyActivityCard();
    }

    final List<Map<String, dynamic>> recent = _applications.take(4).toList();

    return Column(
      children: [
        for (int index = 0; index < recent.length; index++) ...[
          _buildActivityCard(recent[index]),

          if (index != recent.length - 1) const SizedBox(height: 7),
        ],
      ],
    );
  }

  Widget _buildActivityCard(Map<String, dynamic> application) {
    final String centreName = _textValue(
      application['centre_name'],
      fallback: 'Recovery Centre',
    );

    final String status = _textValue(
      application['status'],
      fallback: 'pending',
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _openApplicationDetail(application);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 7,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF8D9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.handshake_outlined,
                  color: Color(0xFFC4A54C),
                  size: 18,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      centreName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF302A30),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),

                    const SizedBox(height: 3),

                    const Text(
                      'New partnership application',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _subtitleColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        _buildStatusBadge(status),

                        const SizedBox(width: 7),

                        Flexible(
                          child: Text(
                            _formatDateTime(application['applied_at']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _subtitleColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFB6AFB5),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyActivityCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: const Column(
        children: [
          Icon(Icons.inbox_outlined, color: Color(0xFFB4AAB2), size: 29),

          SizedBox(height: 8),

          Text(
            'No recent partnership applications.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _subtitleColor,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD4E2)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, color: _darkPink, size: 25),

          const SizedBox(height: 7),

          Text(
            _errorMessage ?? 'Unable to load dashboard.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6E5660),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 8),

          TextButton(
            onPressed: () {
              _loadDashboard();
            },
            child: const Text(
              'Try Again',
              style: TextStyle(
                color: _darkPink,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // STATUS BADGE
  // ==========================================================================

  Widget _buildStatusBadge(String status) {
    final String normalised = status.toLowerCase().trim();

    Color background;
    Color foreground;

    switch (normalised) {
      case 'approved':
        background = const Color(0xFFE5F6EA);
        foreground = const Color(0xFF3D9B5B);
        break;

      case 'rejected':
        background = const Color(0xFFFFE5EA);
        foreground = const Color(0xFFD85068);
        break;

      default:
        background = const Color(0xFFFFF3D7);
        foreground = const Color(0xFFB88628);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _capitalise(normalised),
        style: TextStyle(
          color: foreground,
          fontSize: 7.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ==========================================================================
  // HELPERS
  // ==========================================================================

  String _textValue(dynamic value, {String fallback = '-'}) {
    if (value == null) {
      return fallback;
    }

    final String text = value.toString().trim();

    if (text.isEmpty) {
      return fallback;
    }

    return text;
  }

  String _capitalise(String value) {
    if (value.isEmpty) {
      return value;
    }

    return '${value[0].toUpperCase()}'
        '${value.substring(1)}';
  }

  String _formatDateTime(dynamic value) {
    if (value == null) {
      return '-';
    }

    final DateTime? dateTime = DateTime.tryParse(value.toString());

    if (dateTime == null) {
      return value.toString();
    }

    final DateTime local = dateTime.toLocal();

    const List<String> months = <String>[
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

    final String day = local.day.toString().padLeft(2, '0');

    final String month = months[local.month - 1];

    final String year = local.year.toString();

    final int hour12 = local.hour == 0
        ? 12
        : local.hour > 12
        ? local.hour - 12
        : local.hour;

    final String minute = local.minute.toString().padLeft(2, '0');

    final String period = local.hour >= 12 ? 'PM' : 'AM';

    return '$day $month $year, '
        '$hour12:$minute $period';
  }
}
