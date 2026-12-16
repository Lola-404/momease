import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/premium_service.dart';

// ============================================================
// PREMIUM PACKAGE DETAILS SCREEN
// ============================================================

class PremiumPackageDetailsScreen extends StatefulWidget {
  const PremiumPackageDetailsScreen({super.key});

  @override
  State<PremiumPackageDetailsScreen> createState() =>
      _PremiumPackageDetailsScreenState();
}

class _PremiumPackageDetailsScreenState
    extends State<PremiumPackageDetailsScreen> {
  // ============================================================
  // MOMEASE THEME
  // ============================================================

  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFE90083);
  static const Color _purple = Color(0xFFB832E8);
  static const Color _line = Color(0xFFF0EDF1);

  // ============================================================
  // PAYMENT STATE
  // ============================================================

  bool _isStartingPayment = false;

  // ============================================================
  // PREMIUM FEATURES
  // ============================================================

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

  // ============================================================
  // START PAYPAL PAYMENT
  // ============================================================

  Future<void> _startPayPalPayment() async {
    if (_isStartingPayment) {
      debugPrint(
        '[PremiumPackageDetails] '
        'Payment request ignored because another request is running.',
      );
      return;
    }

    debugPrint('[PremiumPackageDetails] Upgrade Now tapped.');

    if (!mounted) return;

    setState(() {
      _isStartingPayment = true;
    });

    try {
      // ----------------------------------------------------------
      // STEP 1: CHECK CURRENT PREMIUM STATUS
      // ----------------------------------------------------------

      debugPrint(
        '[PremiumPackageDetails] '
        'Checking current Premium status.',
      );

      final bool alreadyPremium = await PremiumService.instance
          .isPremiumActive();

      if (!mounted) return;

      if (alreadyPremium) {
        debugPrint(
          '[PremiumPackageDetails] '
          'Premium is already active. Payment will not be started.',
        );

        await _showAlreadyPremiumDialog();
        return;
      }

      // ----------------------------------------------------------
      // STEP 2: CREATE PAYPAL ORDER
      //
      // paypal-create-order is responsible for creating the
      // pending package subscription / PayPal order on backend.
      // ----------------------------------------------------------

      debugPrint(
        '[PremiumPackageDetails] '
        'Requesting PayPal order from secure backend.',
      );

      final PayPalOrderResult order = await PremiumService.instance
          .createPayPalOrder();

      if (!mounted) return;

      debugPrint(
        '[PremiumPackageDetails] '
        'PayPal order created successfully. '
        'Order ID: ${order.orderId}, '
        'Subscription ID: ${order.subscriptionId}, '
        'Amount: ${order.currency} ${order.amount.toStringAsFixed(2)}.',
      );

      // ----------------------------------------------------------
      // STEP 3: VERIFY ORDER INFORMATION
      // ----------------------------------------------------------

      if (order.orderId.trim().isEmpty) {
        throw const PremiumException(
          'PayPal Order ID is missing. Please try again.',
        );
      }

      if (order.subscriptionId <= 0) {
        throw const PremiumException(
          'Premium subscription information is invalid. '
          'Please try again.',
        );
      }

      if (order.approvalUrl.trim().isEmpty) {
        throw const PremiumException(
          'PayPal checkout link is missing. Please try again.',
        );
      }

      // ----------------------------------------------------------
      // STEP 4: VALIDATE PAYPAL APPROVAL URL
      // ----------------------------------------------------------

      final Uri? approvalUri = Uri.tryParse(order.approvalUrl.trim());

      if (approvalUri == null ||
          approvalUri.scheme.toLowerCase() != 'https' ||
          approvalUri.host.isEmpty) {
        debugPrint(
          '[PremiumPackageDetails] '
          'Rejected invalid PayPal approval URL.',
        );

        throw const PremiumException(
          'MomEase received an invalid PayPal checkout link. '
          'Please try again.',
        );
      }

      debugPrint(
        '[PremiumPackageDetails] '
        'PayPal approval URL validated.',
      );

      // ----------------------------------------------------------
      // STEP 5: OPEN PAYPAL IN EXTERNAL BROWSER
      //
      // We intentionally do NOT use WebView.
      // ----------------------------------------------------------

      debugPrint(
        '[PremiumPackageDetails] '
        'Opening PayPal Sandbox in external browser.',
      );

      final bool launched = await launchUrl(
        approvalUri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        debugPrint(
          '[PremiumPackageDetails] '
          'External PayPal browser could not be opened.',
        );

        throw const PremiumException(
          'Unable to open PayPal. Please try again.',
        );
      }

      debugPrint(
        '[PremiumPackageDetails] '
        'PayPal browser opened successfully.',
      );

      debugPrint(
        '[PremiumPackageDetails] '
        'Waiting for PayPal approval and MomEase callback.',
      );

      // ----------------------------------------------------------
      // IMPORTANT
      // ----------------------------------------------------------
      //
      // DO NOT:
      //
      // - activate Premium here
      // - update PackageSubscription to Active here
      // - create a completed Payment here
      // - assume browser launch means payment success
      //
      // Expected flow:
      //
      // MomEase
      //   ↓
      // paypal-create-order
      //   ↓
      // Pending PackageSubscription
      //   ↓
      // PayPal Sandbox
      //   ↓
      // Buyer approves simulated payment
      //   ↓
      // Cloudflare Worker callback
      //   ↓
      // io.momease.app://paypal-success?orderId=...
      //   ↓
      // main.dart
      //   ↓
      // PremiumService.capturePendingPayPalOrder()
      //   ↓
      // paypal-capture-order
      //   ↓
      // Payment = Completed
      //   ↓
      // PackageSubscription = Active
      //   ↓
      // Premium unlocked
      //
      // PremiumService already stores the pending order so
      // main.dart can recover the matching subscription ID
      // when the callback arrives.
    } on PremiumException catch (error) {
      debugPrint(
        '[PremiumPackageDetails] '
        'Premium payment error: ${error.message}',
      );

      if (!mounted) return;

      await _showPaymentErrorDialog(error.message);
    } catch (error, stackTrace) {
      debugPrint(
        '[PremiumPackageDetails] '
        'Unexpected payment error: $error',
      );

      debugPrintStack(
        label: '[PremiumPackageDetails] Payment stack trace',
        stackTrace: stackTrace,
      );

      if (!mounted) return;

      await _showPaymentErrorDialog(
        'Unable to start PayPal payment. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isStartingPayment = false;
        });
      }

      debugPrint(
        '[PremiumPackageDetails] '
        'Start-payment process finished.',
      );
    }
  }

  // ============================================================
  // ALREADY PREMIUM DIALOG
  // ============================================================

  Future<void> _showAlreadyPremiumDialog() async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 25,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF2E8FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: _purple,
                    size: 34,
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'Premium Already Active',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 9),

                const Text(
                  'MomEase Full Access is already active '
                  'for your account. No additional payment '
                  'is required.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF80737A),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 22),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _pink,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: const Text(
                      'Got It',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // PAYMENT ERROR DIALOG
  // ============================================================

  Future<void> _showPaymentErrorDialog(String message) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 25,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFE8EE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: _pink,
                    size: 34,
                  ),
                ),

                const SizedBox(height: 18),

                const Text(
                  'Unable to Start Payment',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 9),

                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF80737A),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 22),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _pink,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: const Text(
                      'Try Again',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // MOMEASE STANDARD HEADER
  // ============================================================

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: _isStartingPayment
              ? null
              : () {
                  debugPrint(
                    '[PremiumPackageDetails] '
                    'Back button tapped.',
                  );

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
            // ----------------------------------------------------
            // HEADER
            // ----------------------------------------------------
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _buildHeader(context),
                ),
              ),
            ),

            // ----------------------------------------------------
            // SCROLLABLE CONTENT
            // ----------------------------------------------------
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

            // ----------------------------------------------------
            // FIXED UPGRADE BUTTON
            // ----------------------------------------------------
            _buildBottomButton(),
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
                    'One-time purchase to unlock the '
                    'complete MomEase experience.',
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
                'assets/images/bunny/'
                'bunny_package_details_1.png',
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
          final _PremiumFeature feature = _features[index];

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
              'assets/images/icons/${feature.icon}',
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
                'assets/images/bunny/'
                'bunny_package_details_2.png',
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

  Widget _buildBottomButton() {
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
              gradient: _isStartingPayment
                  ? const LinearGradient(
                      colors: [Color(0xFFC7C2C8), Color(0xFFAAA5AC)],
                    )
                  : const LinearGradient(
                      colors: [Color(0xFFF52E91), Color(0xFFB632E8)],
                    ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: _isStartingPayment
                  ? const []
                  : [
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
                onTap: _isStartingPayment ? null : _startPayPalPayment,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: _isStartingPayment
                        ? const Row(
                            key: ValueKey<String>('loading'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),

                              SizedBox(width: 10),

                              Text(
                                'Preparing PayPal...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            key: ValueKey<String>('ready'),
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
