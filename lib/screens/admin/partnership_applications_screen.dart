import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/clinic_admin_bottom_nav.dart';
import '../home/clinic_admin_home_screen.dart';
import 'partnership_application_detail_screen.dart';

class PartnershipApplicationsScreen extends StatefulWidget {
  const PartnershipApplicationsScreen({super.key});

  @override
  State<PartnershipApplicationsScreen> createState() =>
      _PartnershipApplicationsScreenState();
}

class _PartnershipApplicationsScreenState
    extends State<PartnershipApplicationsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _applications = <Map<String, dynamic>>[];

  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _titleColor = Color(0xFF171717);
  static const Color _sectionColor = Color(0xFF282228);
  static const Color _subtitleColor = Color(0xFF6F6A72);
  static const Color _borderColor = Color(0xFFF0EDF0);

  @override
  void initState() {
    super.initState();

    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Initialising partnership applications screen.',
    );

    _loadApplications();
  }

  // ==========================================================================
  // LOAD APPLICATIONS
  // ==========================================================================

  Future<void> _loadApplications({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Loading partnership applications...',
    );

    try {
      final List<dynamic> response = await _supabase
          .from('partnership_applications')
          .select()
          .order('applied_at', ascending: false);

      final List<Map<String, dynamic>> applications = response
          .map((dynamic item) => Map<String, dynamic>.from(item as Map))
          .toList();

      if (!mounted) {
        return;
      }

      setState(() {
        _applications = applications;
        _isLoading = false;
        _errorMessage = null;
      });

      debugPrint(
        '[PartnershipApplicationsScreen] '
        'Applications loaded successfully. '
        'Total: ${applications.length}, '
        'Pending: ${_pendingApplications.length}',
      );
    } on PostgrestException catch (error, stackTrace) {
      debugPrint(
        '[PartnershipApplicationsScreen] '
        'Supabase error while loading applications: '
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
        '[PartnershipApplicationsScreen] '
        'Unexpected error while loading applications: '
        '$error',
      );

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Something went wrong while loading the applications.';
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

  // ==========================================================================
  // NAVIGATION
  // ==========================================================================

  void _openApplicationDetail(Map<String, dynamic> application) {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Opening application detail. '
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
            '[PartnershipApplicationsScreen] '
            'Returned from application detail.',
          );

          _loadApplications(showLoading: false);
        });
  }

  void _openHome() {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Home navigation selected.',
    );

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const ClinicAdminHomeScreen();
        },
      ),
      (Route<dynamic> route) => false,
    );
  }

  void _onPartnershipsSelected() {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Partnerships navigation selected. '
      'Already on Partnership Applications screen.',
    );
  }

  void _onUsersSelected() {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Users navigation selected. '
      'Screen not connected yet.',
    );
  }

  void _onServicesSelected() {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Services navigation selected. '
      'Screen not connected yet.',
    );
  }

  void _onReportsSelected() {
    debugPrint(
      '[PartnershipApplicationsScreen] '
      'Reports navigation selected. '
      'Screen not connected yet.',
    );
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

                  return _buildApplicationsView(
                    horizontalPadding: horizontalPadding,
                  );
                },
              ),
            ),

            ClinicAdminBottomNav(
              selectedIndex: 3,
              onUsersTap: _onUsersSelected,
              onServicesTap: _onServicesSelected,
              onHomeTap: _openHome,
              onPartnershipsTap: _onPartnershipsSelected,
              onReportsTap: _onReportsSelected,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // APPLICATIONS VIEW
  // ==========================================================================

  Widget _buildApplicationsView({required double horizontalPadding}) {
    return RefreshIndicator(
      color: _darkPink,
      onRefresh: () => _loadApplications(showLoading: false),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                8,
                horizontalPadding,
                0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _buildPageHeader(),
                ),
              ),
            ),
          ),

          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: _darkPink,
                ),
              ),
            )
          else if (_errorMessage != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  25,
                  horizontalPadding,
                  20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: _buildErrorCard(),
                  ),
                ),
              ),
            )
          else if (_pendingApplications.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyApplications(),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                18,
                horizontalPadding,
                24,
              ),
              sliver: SliverList.separated(
                itemCount: _pendingApplications.length,
                separatorBuilder: (BuildContext context, int index) {
                  return const SizedBox(height: 9);
                },
                itemBuilder: (BuildContext context, int index) {
                  final Map<String, dynamic> application =
                      _pendingApplications[index];

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: _buildApplicationListCard(application),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PAGE HEADER
  // ==========================================================================

  Widget _buildPageHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(50),
          onTap: _openHome,
          child: const SizedBox(
            width: 35,
            height: 35,
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _darkPink,
              size: 18,
            ),
          ),
        ),

        const SizedBox(width: 7),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Partnership Applications',
                style: TextStyle(
                  color: _titleColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Review recovery centre partnership requests.',
                style: TextStyle(
                  color: _subtitleColor,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // APPLICATION CARD
  // ==========================================================================

  Widget _buildApplicationListCard(Map<String, dynamic> application) {
    final String centreName = _textValue(
      application['centre_name'],
      fallback: 'Recovery Centre',
    );

    final String contactPerson = _textValue(
      application['contact_person'],
      fallback: '-',
    );

    final String address = _textValue(
      application['centre_address'],
      fallback: '-',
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
          padding: const EdgeInsets.all(14),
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEAF2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.apartment_rounded,
                  color: _darkPink,
                  size: 20,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      centreName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _sectionColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      contactPerson,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _subtitleColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8C858C),
                        fontSize: 8.5,
                        fontWeight: FontWeight.w400,
                        height: 1.25,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Row(
                      children: [
                        _buildStatusBadge(status),

                        const SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            _formatDateTime(application['applied_at']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: Color(0xFF9C959B),
                              fontSize: 8,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFB9B2B8),
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // EMPTY STATE
  // ==========================================================================

  Widget _buildEmptyApplications() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.handshake_outlined, color: Color(0xFFC9BEC6), size: 42),

            SizedBox(height: 10),

            Text(
              'No pending partnership applications.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _subtitleColor,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // ERROR STATE
  // ==========================================================================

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
            _errorMessage ?? 'Unable to load partnership applications.',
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
              _loadApplications();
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
