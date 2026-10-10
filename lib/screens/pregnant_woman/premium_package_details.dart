import 'package:flutter/material.dart';

class PremiumPackageDetailsScreen extends StatelessWidget {
  const PremiumPackageDetailsScreen({super.key});

  // MomEase theme
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFE90083);
  static const Color _purple = Color(0xFFB832E8);
  static const Color _line = Color(0xFFF0EDF1);

  static const List<_PremiumFeature> _features = [
    _PremiumFeature(
      title: 'Pregnancy Health Monitoring',
      icon: 'icon_health.png',
      color: Color(0xFFF16AA5),
    ),
    _PremiumFeature(
      title: 'Symptom & Emotional Monitoring',
      icon: 'icon_emotional.png',
      color: Color(0xFFB66AF4),
    ),
    _PremiumFeature(
      title: 'Pregnancy Care & Reminders',
      icon: 'icon_reminders.png',
      color: Color(0xFF62A7FF),
    ),
    _PremiumFeature(
      title: 'Emergency SOS',
      icon: 'icon_emergency.png',
      color: Color(0xFFFF727A),
    ),
    _PremiumFeature(
      title: 'Caregiver Linking',
      icon: 'icon_caregiver.png',
      color: Color(0xFF30C4B6),
    ),
    _PremiumFeature(
      title: 'Teleconsultation',
      icon: 'icon_teleconsultation.png',
      color: Color(0xFF8882F5),
    ),
    _PremiumFeature(
      title: 'Prenatal Record Management',
      icon: 'icon_prenatal_record.png',
      color: Color(0xFF5B9CFF),
    ),
    _PremiumFeature(
      title: 'Learning Centre',
      icon: 'icon_learning.png',
      color: Color(0xFFF2B735),
    ),
    _PremiumFeature(
      title: 'Community',
      icon: 'icon_community.png',
      color: Color(0xFFFF7C9D),
    ),
    _PremiumFeature(
      title: 'Other MomEase Premium Features',
      icon: 'icon_premium.png',
      color: Color(0xFF35C4E5),
    ),
  ];

  void _showPaymentMessage(BuildContext context) {
    debugPrint('[PremiumPackageDetails] Upgrade button tapped.');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Premium payment is not available yet.',
          style: TextStyle(fontSize: 12),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ============================================================
  // MOM EASE STANDARD HEADER
  // Same design as Pregnant Profile
  // ============================================================

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () {
            debugPrint('[PremiumPackageDetails] Back button tapped.');

            Navigator.of(context).pop();
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _navy,
            size: 20,
          ),
          tooltip: 'Back',
        ),

        const Expanded(
          child: Text(
            'Subscription Details',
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

  // ============================================================
  // MAIN PAGE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        child: Column(
          children: [
            // Header matches My Profile
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _buildHeader(context),
                ),
              ),
            ),

            // Scrollable page content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPackageCard(),

                        const SizedBox(height: 25),

                        const Text(
                          'Features Unlocked',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 13),

                        _buildFeaturesCard(),

                        const SizedBox(height: 20),

                        _buildBottomInfoCard(),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Fixed upgrade button
            _buildBottomButton(context),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PREMIUM PACKAGE CARD
  // ============================================================

  Widget _buildPackageCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 176),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFEFF5), Color(0xFFF4EBFF), Color(0xFFECE7FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 19, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 180,
                  child: Text(
                    'MomEase Full Access',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'RM 88',
                  style: TextStyle(
                    color: _pink,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),

                const SizedBox(height: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE0EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'One-Time Payment',
                    style: TextStyle(
                      color: _pink,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                const SizedBox(
                  width: 185,
                  child: Text(
                    'One-time purchase to unlock the complete MomEase experience.',
                    style: TextStyle(
                      color: Color(0xFF756B7A),
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: -4,
            bottom: -3,
            child: IgnorePointer(
              child: Image.asset(
                'assets/images/bunny_package_details_1.png',
                width: 145,
                height: 165,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PREMIUM FEATURES LIST
  // ============================================================

  Widget _buildFeaturesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: List.generate(_features.length, (index) {
          final feature = _features[index];

          return Column(
            children: [
              _buildFeatureRow(feature),

              if (index != _features.length - 1)
                const Divider(height: 1, thickness: 0.7, color: _line),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildFeatureRow(_PremiumFeature feature) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: feature.color.withValues(alpha: 0.11),
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/images/${feature.icon}',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Icon(Icons.star_rounded, color: feature.color, size: 19);
              },
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              feature.title,
              style: const TextStyle(
                color: Color(0xFF33313A),
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Icon(
            Icons.check_circle_outline_rounded,
            size: 19,
            color: feature.color,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOTTOM INFORMATION CARD
  // ============================================================

  Widget _buildBottomInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 15, 115, 15),
      constraints: const BoxConstraints(minHeight: 105),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE5B6)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 17,
                    color: Color(0xFFE5A823),
                  ),

                  SizedBox(width: 7),

                  Expanded(
                    child: Text(
                      'Without Full Access',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              SizedBox(height: 8),

              Text(
                'Upgrade to unlock all Premium features.',
                style: TextStyle(
                  color: Color(0xFF80737A),
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),

          Positioned(
            right: -112,
            bottom: -20,
            child: IgnorePointer(
              child: Image.asset(
                'assets/images/bunny_package_details_2.png',
                width: 115,
                height: 120,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FIXED UPGRADE BUTTON
  // ============================================================

  Widget _buildBottomButton(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: _line)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            width: double.infinity,
            height: 49,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF52E91), Color(0xFFB632E8)],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: () => _showPaymentMessage(context),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Upgrade Now',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    SizedBox(width: 8),

                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PREMIUM FEATURE MODEL
// ============================================================

class _PremiumFeature {
  final String title;
  final String icon;
  final Color color;

  const _PremiumFeature({
    required this.title,
    required this.icon,
    required this.color,
  });
}
