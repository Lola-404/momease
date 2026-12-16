import 'package:material_ui/material_ui.dart';

import '../../services/admin_partnership_service.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';

class PartnershipApplicationDetailScreen extends StatefulWidget {
  const PartnershipApplicationDetailScreen({
    super.key,
    required this.application,
  });

  final Map<String, dynamic> application;

  @override
  State<PartnershipApplicationDetailScreen> createState() =>
      _PartnershipApplicationDetailScreenState();
}

class _PartnershipApplicationDetailScreenState
    extends State<PartnershipApplicationDetailScreen> {
  final AdminPartnershipService _adminPartnershipService =
      AdminPartnershipService();

  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _titleColor = Color(0xFF171717);
  static const Color _sectionColor = Color(0xFF282228);
  static const Color _subtitleColor = Color(0xFF6F6A72);
  static const Color _borderColor = Color(0xFFF0EDF0);

  bool _isApproving = false;

  Map<String, dynamic> get application => widget.application;

  bool get _isPending {
    return _textValue(
          application['status'],
          fallback: 'pending',
        ).toLowerCase().trim() ==
        'pending';
  }

  @override
  Widget build(BuildContext context) {
    debugPrint(
      '[PartnershipApplicationDetailScreen] '
      'Displaying application ID: ${application['application_id']}',
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double screenWidth = constraints.maxWidth;

            final double horizontalPadding =
                (screenWidth * 0.05).clamp(16.0, 22.0);

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                8,
                horizontalPadding,
                28,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSubPageHeader(context),

                      const SizedBox(height: 18),

                      _buildDetailHeader(),

                      const SizedBox(height: 12),

                      _buildDetailSection(
                        title: 'Centre Information',
                        icon: Icons.apartment_rounded,
                        children: [
                          _buildDetailRow(
                            'Centre Name',
                            _textValue(application['centre_name']),
                          ),
                          _buildDetailRow(
                            'Centre Address',
                            _textValue(application['centre_address']),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      _buildDetailSection(
                        title: 'Contact Information',
                        icon: Icons.person_outline_rounded,
                        children: [
                          _buildDetailRow(
                            'Contact Person',
                            _textValue(application['contact_person']),
                          ),
                          _buildDetailRow(
                            'Email',
                            _textValue(application['contact_email']),
                          ),
                          _buildDetailRow(
                            'Contact Number',
                            _textValue(application['contact_number']),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      _buildDetailSection(
                        title: 'Application Information',
                        icon: Icons.description_outlined,
                        children: [
                          _buildDetailRow(
                            'Application ID',
                            _textValue(application['application_id']),
                          ),
                          _buildDetailRow(
                            'Status',
                            _capitalise(
                              _textValue(
                                application['status'],
                                fallback: 'pending',
                              ),
                            ),
                          ),
                          _buildDetailRow(
                            'Applied At',
                            _formatDateTime(application['applied_at']),
                          ),
                        ],
                      ),

                      const SizedBox(height: 17),

                      _buildReviewNotice(),

                      if (_isPending) ...[
                        const SizedBox(height: 14),
                        _buildReviewActions(),
                      ],

                      const SizedBox(height: 10),

                      Center(
                        child: TextButton(
                          onPressed: _isApproving
                              ? null
                              : () {
                                  debugPrint(
                                    '[PartnershipApplicationDetailScreen] '
                                    'Back to applications selected.',
                                  );

                                  Navigator.of(context).pop();
                                },
                          child: const Text(
                            'Back to Applications',
                            style: TextStyle(
                              color: _darkPink,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ==========================================================================
  // APPROVE VALIDATION
  // ==========================================================================

  Future<void> _approveApplication() async {
    if (_isApproving) {
      return;
    }

    final int? applicationId =
        _parseApplicationId(application['application_id']);

    if (applicationId == null || applicationId <= 0) {
      debugPrint(
        '[PartnershipApplicationDetailScreen] '
        'Approve stopped because application ID is invalid.',
      );

      if (!mounted) {
        return;
      }

      await MomEaseErrorDialog.show(
        context,
        message:
            'This partnership application has an invalid application ID.',
      );

      return;
    }

    debugPrint(
      '[PartnershipApplicationDetailScreen] '
      'Approve validation selected for application $applicationId.',
    );

    setState(() {
      _isApproving = true;
    });

    try {
      final AdminPartnershipReviewResult result =
          await _adminPartnershipService.approveApplication(
        applicationId: applicationId,
      );

      if (!mounted) {
        return;
      }

      debugPrint(
        '[PartnershipApplicationDetailScreen] '
        'Approve validation completed for application $applicationId.',
      );

      if (result.isApprovalValidation) {
        await MomEaseSuccessDialog.show(
          context,
          message:
              'Approval validation successful. '
              'The Clinic Admin and application were verified correctly.',
        );

        return;
      }

      if (result.isApproved) {
        await MomEaseSuccessDialog.show(
          context,
          message: result.message,
        );

        if (!mounted) {
          return;
        }

        Navigator.of(context).pop(true);

        return;
      }

      await MomEaseSuccessDialog.show(
        context,
        message: result.message,
      );
    } on AdminPartnershipException catch (error) {
      debugPrint(
        '[PartnershipApplicationDetailScreen] '
        'Approve validation failed.',
      );

      if (!mounted) {
        return;
      }

      await MomEaseErrorDialog.show(
        context,
        message: error.message,
      );
    } catch (error) {
      debugPrint(
        '[PartnershipApplicationDetailScreen] '
        'Unexpected approve validation error: ${error.runtimeType}',
      );

      if (!mounted) {
        return;
      }

      await MomEaseErrorDialog.show(
        context,
        message:
            'An unexpected error occurred while validating the application.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isApproving = false;
        });
      }
    }
  }

  // ==========================================================================
  // PAGE HEADER
  // ==========================================================================

  Widget _buildSubPageHeader(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(50),
          onTap: _isApproving
              ? null
              : () {
                  debugPrint(
                    '[PartnershipApplicationDetailScreen] '
                    'Header back button selected.',
                  );

                  Navigator.of(context).pop();
                },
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
                'Application Details',
                style: TextStyle(
                  color: _titleColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Review the submitted recovery centre information.',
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
  // DETAIL HEADER
  // ==========================================================================

  Widget _buildDetailHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF7D9EC),
            Color(0xFFF1DDF3),
          ],
        ),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.80),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.handshake_outlined,
              color: _darkPink,
              size: 22,
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _textValue(
                    application['centre_name'],
                    fallback: 'Recovery Centre',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF352631),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                _buildStatusBadge(
                  _textValue(
                    application['status'],
                    fallback: 'pending',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // DETAIL SECTION
  // ==========================================================================

  Widget _buildDetailSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEAF2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: _darkPink,
                  size: 17,
                ),
              ),

              const SizedBox(width: 9),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _sectionColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          ...children,
        ],
      ),
    );
  }

  // ==========================================================================
  // DETAIL ROW
  // ==========================================================================

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF8A838A),
                fontSize: 9,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF3A343A),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // REVIEW NOTICE
  // ==========================================================================

  Widget _buildReviewNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F1FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE8DFFC),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFF9D63D8),
            size: 18,
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              _isPending
                  ? 'Review this application before making a decision. '
                      'Approve is currently connected to the secure '
                      'validation stage.'
                  : 'This partnership application has already been reviewed.',
              style: const TextStyle(
                color: Color(0xFF51445A),
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // REVIEW ACTIONS
  // ==========================================================================

  Widget _buildReviewActions() {
    return LayoutBuilder(
      builder: (
        BuildContext context,
        BoxConstraints constraints,
      ) {
        final bool compact = constraints.maxWidth < 330;

        final Widget rejectButton = SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: null,
            style: OutlinedButton.styleFrom(
              disabledForegroundColor: const Color(0xFFAAA3AA),
              side: const BorderSide(
                color: Color(0xFFE2DDE2),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: const Text(
              'Reject',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );

        final Widget approveButton = SizedBox(
          height: 44,
          child: ElevatedButton(
            onPressed: _isApproving
                ? null
                : _approveApplication,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: _darkPink,
              disabledBackgroundColor:
                  _darkPink.withValues(alpha: 0.55),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: _isApproving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Approve',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        );

        if (compact) {
          return Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: approveButton,
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: rejectButton,
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: rejectButton,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: approveButton,
            ),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // STATUS BADGE
  // ==========================================================================

  Widget _buildStatusBadge(String status) {
    final String normalised =
        status.toLowerCase().trim();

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
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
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

  String _textValue(
    dynamic value, {
    String fallback = '-',
  }) {
    if (value == null) {
      return fallback;
    }

    final String text =
        value.toString().trim();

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

  int? _parseApplicationId(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value);
    }

    return null;
  }

  String _formatDateTime(dynamic value) {
    if (value == null) {
      return '-';
    }

    final DateTime? dateTime =
        DateTime.tryParse(value.toString());

    if (dateTime == null) {
      return value.toString();
    }

    final DateTime local =
        dateTime.toLocal();

    const List<String> months =
        <String>[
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

    final String day =
        local.day.toString().padLeft(2, '0');

    final String month =
        months[local.month - 1];

    final String year =
        local.year.toString();

    final int hour12 = local.hour == 0
        ? 12
        : local.hour > 12
            ? local.hour - 12
            : local.hour;

    final String minute =
        local.minute.toString().padLeft(2, '0');

    final String period =
        local.hour >= 12 ? 'PM' : 'AM';

    return '$day $month $year, '
        '$hour12:$minute $period';
  }
}