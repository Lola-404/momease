import 'package:material_ui/material_ui.dart';

import '../../utils/app_styles.dart';
import 'pregnant_register_screen.dart';
import 'caregiver_register_screen.dart';
import 'provider_register_screen.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  // ==========================================================================
  // SELECTED ROLE
  // ==========================================================================

  String? _selectedRole;
  // ==========================================================================
  // ROLE DATA
  // ==========================================================================

  static const List<_RoleOption> _roles = [
    _RoleOption(
      role: 'pregnant_woman',
      title: 'Pregnant Mother',
      description: 'Track pregnancy, health,\nand support',
      imagePath: 'assets/images/auth/role_pregnant_woman.png',
      borderColor: Color(0xFFFFB5D3),
      imageBackground: AppStyles.softPinkBackground,
    ),
    _RoleOption(
      role: 'caregiver',
      title: 'Family / Husband',
      description: 'Stay connected and support\nher journey',
      imagePath: 'assets/images/auth/role_family.png',
      borderColor: Color(0xFFD9C9FF),
      imageBackground: AppStyles.softPurpleBackground,
    ),
    _RoleOption(
      role: 'confinement_provider',
      title: 'Recovery Centre',
      description: 'Provide care services and\nconnect with mothers',
      imagePath: 'assets/images/auth/role_recovery_centre.png',
      borderColor: Color(0xFFBFDDFD),
      imageBackground: AppStyles.softBlueBackground,
    ),
  ];

  // ==========================================================================
  // CONTINUE
  // ==========================================================================

  void _handleContinue() {
    if (_selectedRole == null) {
      _showMessage('Please choose your role.');
      return;
    }

    switch (_selectedRole) {
      // ======================================================================
      // PREGNANT MOTHER
      // ======================================================================

      case 'pregnant_woman':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const PregnantRegisterScreen(),
          ),
        );
        break;

      // ======================================================================
      // CAREGIVER / FAMILY / HUSBAND
      // ======================================================================

      case 'caregiver':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const CaregiverRegisterScreen(),
          ),
        );
        break;

      // ======================================================================
      // RECOVERY CENTRE / PROVIDER
      // ======================================================================

      case 'confinement_provider':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const ProviderRegisterScreen(),
          ),
        );
        break;

      default:
        _showMessage('Please choose a valid role.');
    }
  }

  // ==========================================================================
  // BACK
  // ==========================================================================

  void _handleBack() {
    Navigator.of(context).pop();
  }

  // ==========================================================================
  // MESSAGE
  // ==========================================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyles.white,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double screenHeight = constraints.maxHeight;

          // ==================================================================
          // RESPONSIVE HEIGHT LEVELS
          // ==================================================================

          final bool compactHeight = screenHeight < 850;
          final bool veryCompactHeight = screenHeight < 700;

          // ==================================================================
          // RESPONSIVE WIDTH
          // ==================================================================

          final double horizontalPadding = (screenWidth * 0.058).clamp(
            20.0,
            32.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          // ==================================================================
          // LOGO
          // ==================================================================

          final double logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);

          // ==================================================================
          // BUNNY
          // ==================================================================

          final double bunnyWidth = (screenWidth * 0.34).clamp(112.0, 150.0);

          // ==================================================================
          // VERTICAL SPACING
          // ==================================================================

          final double topSpacing = veryCompactHeight
              ? 18.0
              : compactHeight
              ? 24.0
              : 30.0;

          final double logoBottomSpacing = veryCompactHeight
              ? 8.0
              : compactHeight
              ? 12.0
              : 18.0;

          final double headerBottomSpacing = veryCompactHeight
              ? 8.0
              : compactHeight
              ? 10.0
              : 14.0;

          // ==================================================================
          // ROLE CARD SIZE
          // ==================================================================

          final double cardHeight = veryCompactHeight
              ? 88.0
              : compactHeight
              ? 94.0
              : 102.0;

          final double cardSpacing = veryCompactHeight
              ? 8.0
              : compactHeight
              ? 9.0
              : 12.0;

          final double cardsToButtonSpacing = veryCompactHeight
              ? 14.0
              : compactHeight
              ? 18.0
              : 26.0;

          return Stack(
            fit: StackFit.expand,
            children: [
              // ==============================================================
              // AUTH BACKGROUND
              // ==============================================================
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth/auth_background.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),

              // ==============================================================
              // CONTENT
              // ==============================================================
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    final double availableHeight = safeConstraints.maxHeight;

                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: availableHeight),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: contentMaxWidth,
                              ),
                              child: Padding(
                                padding: EdgeInsets.only(
                                  top: topSpacing,
                                  bottom: 24.0,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // ========================================
                                    // LOGO
                                    // ========================================
                                    Center(
                                      child: Image.asset(
                                        'assets/images/branding/momease_logo.png',
                                        width: logoWidth,
                                        fit: BoxFit.contain,
                                      ),
                                    ),

                                    SizedBox(height: logoBottomSpacing),

                                    // ========================================
                                    // TITLE + BUNNY
                                    // ========================================
                                    _buildHeader(
                                      screenWidth: screenWidth,
                                      bunnyWidth: bunnyWidth,
                                      compactHeight: compactHeight,
                                      veryCompactHeight: veryCompactHeight,
                                    ),

                                    SizedBox(height: headerBottomSpacing),

                                    // ========================================
                                    // ROLE CARDS
                                    // ========================================
                                    for (int i = 0; i < _roles.length; i++) ...[
                                      _buildRoleCard(
                                        option: _roles[i],
                                        cardHeight: cardHeight,
                                        screenWidth: screenWidth,
                                      ),

                                      if (i != _roles.length - 1)
                                        SizedBox(height: cardSpacing),
                                    ],

                                    SizedBox(height: cardsToButtonSpacing),

                                    // ========================================
                                    // CONTINUE BUTTON
                                    // ========================================
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: (screenWidth * 0.07).clamp(
                                          8.0,
                                          28.0,
                                        ),
                                      ),
                                      child: _buildContinueButton(),
                                    ),

                                    SizedBox(
                                      height: veryCompactHeight
                                          ? 3.0
                                          : compactHeight
                                          ? 4.0
                                          : 7.0,
                                    ),

                                    // ========================================
                                    // BACK BUTTON
                                    // ========================================
                                    Center(
                                      child: TextButton(
                                        onPressed: _handleBack,
                                        style: AppStyles.textButtonStyle(),
                                        child: const Text(
                                          'Back',
                                          style: AppStyles.textButton,
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 16),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================================
  // HEADER
  // ==========================================================================

  Widget _buildHeader({
    required double screenWidth,
    required double bunnyWidth,
    required bool compactHeight,
    required bool veryCompactHeight,
  }) {
    final bool narrowScreen = screenWidth < 360;

    final double actualBunnyWidth = narrowScreen
        ? bunnyWidth * 0.90
        : bunnyWidth;

    final double headerHeight = veryCompactHeight
        ? 116.0
        : compactHeight
        ? 128.0
        : 145.0;

    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ==================================================================
          // TITLE + SUBTITLE
          // ==================================================================
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(right: actualBunnyWidth * 0.78),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ==========================================================
                  // MAIN TITLE
                  //
                  // IMPORTANT:
                  // Font size is NOT changed for narrow phones.
                  // All MomEase page titles use AppStyles.pageTitleNavy:
                  // 24 / w800.
                  // FittedBox only protects against overflow.
                  // ==========================================================
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Choose Your Role',
                      maxLines: 1,
                      style: AppStyles.pageTitleNavy,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Tell us who you are so we can\n'
                    'personalize your experience ♥',
                    style: AppStyles.pageSubtitle,
                  ),
                ],
              ),
            ),
          ),

          // ==================================================================
          // BUNNY
          // ==================================================================
          Positioned(
            right: 0,
            bottom: 0,
            child: Image.asset(
              'assets/images/bunny/bunny_hi.png',
              width: actualBunnyWidth,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // ROLE CARD
  // ==========================================================================

  Widget _buildRoleCard({
    required _RoleOption option,
    required double cardHeight,
    required double screenWidth,
  }) {
    final bool isSelected = _selectedRole == option.role;

    final bool narrowScreen = screenWidth < 360;

    final double imageSize = (cardHeight * 0.78).clamp(66.0, 82.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _selectedRole = option.role;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: double.infinity,
        height: cardHeight,
        padding: EdgeInsets.symmetric(
          horizontal: narrowScreen ? 10 : 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.66),
          borderRadius: BorderRadius.circular(AppStyles.cardRadius),
          border: Border.all(
            color: isSelected
                ? AppStyles.pink.withValues(alpha: 0.75)
                : const Color(0xFFE7E7EE),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppStyles.pink.withValues(alpha: 0.06),
                    blurRadius: 9,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            // ================================================================
            // ROLE IMAGE
            // ================================================================
            Container(
              width: imageSize,
              height: imageSize,
              decoration: BoxDecoration(
                color: option.imageBackground,
                borderRadius: BorderRadius.circular(15),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Image.asset(option.imagePath, fit: BoxFit.contain),
              ),
            ),

            SizedBox(width: narrowScreen ? 10 : 14),

            // ================================================================
            // ROLE TEXT
            // ================================================================
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      option.title,
                      maxLines: 1,
                      style: AppStyles.inputLabel.copyWith(fontSize: 14),
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    option.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppStyles.pageSubtitle.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // ================================================================
            // RADIO
            // ================================================================
            _RoleRadio(selected: isSelected),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // CONTINUE BUTTON
  // ==========================================================================

  Widget _buildContinueButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: _handleContinue,
          style: AppStyles.primaryButtonStyle(),
          child: const Text('Continue', style: AppStyles.primaryButtonText),
        ),
      ),
    );
  }
}

// ============================================================================
// CUSTOM RADIO
// ============================================================================

class _RoleRadio extends StatelessWidget {
  final bool selected;

  const _RoleRadio({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 23,
      height: 23,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: selected ? AppStyles.pink : AppStyles.purple,
          width: selected ? 1.8 : 1.2,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 13,
                height: 13,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppStyles.pink,
                ),
              ),
            )
          : null,
    );
  }
}

// ============================================================================
// ROLE UI MODEL
// ============================================================================

class _RoleOption {
  final String role;
  final String title;
  final String description;
  final String imagePath;
  final Color borderColor;
  final Color imageBackground;

  const _RoleOption({
    required this.role,
    required this.title,
    required this.description,
    required this.imagePath,
    required this.borderColor,
    required this.imageBackground,
  });
}
