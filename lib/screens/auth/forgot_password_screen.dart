import 'package:material_ui/material_ui.dart';

import '../../controllers/auth_controller.dart';
import '../../utils/app_styles.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // ==========================================================================
  // CONTROLLERS
  // ==========================================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  final AuthController _authController = AuthController();

  // ==========================================================================
  // LIFECYCLE
  // ==========================================================================

  @override
  void initState() {
    super.initState();

    debugPrint('[FORGOT PASSWORD] Screen initialized.');

    _authController.addListener(_refreshUI);
  }

  @override
  void dispose() {
    debugPrint('[FORGOT PASSWORD] Screen disposed.');

    _authController.removeListener(_refreshUI);

    _authController.dispose();
    _emailController.dispose();

    super.dispose();
  }

  void _refreshUI() {
    if (mounted) {
      setState(() {});
    }
  }

  // ==========================================================================
  // VALIDATION
  // ==========================================================================

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';

    if (email.isEmpty) {
      debugPrint('[FORGOT PASSWORD] Email validation failed: empty email.');

      return 'Please enter your email address.';
    }

    final bool valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

    if (!valid) {
      debugPrint('[FORGOT PASSWORD] Email validation failed: invalid format.');

      return 'Please enter a valid email address.';
    }

    debugPrint('[FORGOT PASSWORD] Email validation passed.');

    return null;
  }

  // ==========================================================================
  // SEND RESET LINK
  // ==========================================================================

  Future<void> _handleSendResetLink() async {
    debugPrint('[FORGOT PASSWORD] Send Reset Link button pressed.');

    FocusScope.of(context).unfocus();

    if (_authController.isLoading) {
      debugPrint(
        '[FORGOT PASSWORD] Request ignored because another reset request is still loading.',
      );

      return;
    }

    debugPrint('[FORGOT PASSWORD] Validating reset form...');

    final bool valid = _formKey.currentState?.validate() ?? false;

    if (!valid) {
      debugPrint('[FORGOT PASSWORD] Reset form validation failed.');

      return;
    }

    debugPrint('[FORGOT PASSWORD] Reset form validation passed.');

    final bool success = await _authController.sendPasswordResetEmail(
      email: _emailController.text.trim(),
    );

    if (!mounted) {
      return;
    }

    if (!success) {
      debugPrint('[FORGOT PASSWORD] Password reset request failed.');

      _showMessage(
        _authController.errorMessage ??
            'Unable to send the reset link. Please try again.',
      );

      return;
    }

    debugPrint(
      '[FORGOT PASSWORD] Password reset request completed successfully.',
    );

    _showMessage('Password reset link has been sent to your email.');
  }

  // ==========================================================================
  // BACK TO LOGIN
  // ==========================================================================

  void _backToLogin() {
    debugPrint('[FORGOT PASSWORD] Back button pressed.');

    FocusScope.of(context).unfocus();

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
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;

          final double screenHeight = constraints.maxHeight;

          final double keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;

          final bool keyboardOpen = keyboardHeight > 0;

          // ==================================================================
          // SAME RESPONSIVE LEVELS AS LOGIN PAGE
          // ==================================================================

          final bool compactHeight = screenHeight < 850;

          final bool veryCompactHeight = screenHeight < 700;

          final bool allowScrolling = keyboardOpen || screenHeight < 650;

          // ==================================================================
          // RESPONSIVE WIDTH
          // ==================================================================

          final double horizontalPadding = (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          // ==================================================================
          // LOGO
          // SAME AS LOGIN PAGE
          // ==================================================================

          final double logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);

          // ==================================================================
          // BUNNY
          // ==================================================================

          final double bunnyWidth = (screenWidth * 0.36).clamp(128.0, 165.0);

          // ==================================================================
          // SPACING
          // SAME LOGO SPACING AS LOGIN PAGE
          // ==================================================================

          final double topSpacing = veryCompactHeight
              ? 16.0
              : compactHeight
              ? 22.0
              : 30.0;

          final double logoBottomSpacing = veryCompactHeight
              ? 7.0
              : compactHeight
              ? 11.0
              : 17.0;

          final double heroHeight = veryCompactHeight
              ? 125.0
              : compactHeight
              ? 140.0
              : 150.0;

          final double fieldSpacing = compactHeight ? 12.0 : 16.0;

          // ==================================================================
          // FORM CONTENT
          // ==================================================================

          Widget formContent = Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: topSpacing,
                    bottom: compactHeight ? 12 : 20,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ================================================
                        // LOGO
                        // ================================================
                        Center(
                          child: Image.asset(
                            'assets/images/branding/momease_logo.png',
                            width: logoWidth,
                            fit: BoxFit.contain,
                          ),
                        ),

                        SizedBox(height: logoBottomSpacing),

                        // ================================================
                        // HERO
                        // ================================================
                        _buildForgotHero(
                          bunnyWidth: bunnyWidth,
                          heroHeight: heroHeight,
                        ),

                        SizedBox(height: compactHeight ? 8 : 12),

                        // ================================================
                        // EMAIL
                        // ================================================
                        const Text(
                          'Email Address',
                          style: AppStyles.inputLabel,
                        ),

                        const SizedBox(height: 6),

                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          enableSuggestions: false,
                          validator: _validateEmail,
                          onFieldSubmitted: (_) {
                            if (!_authController.isLoading) {
                              _handleSendResetLink();
                            }
                          },
                          style: AppStyles.inputText,
                          decoration: AppStyles.inputDecoration(
                            hintText: 'you@example.com',
                            prefixIcon: Icons.mail_outline_rounded,
                          ),
                        ),

                        SizedBox(height: fieldSpacing),

                        // ================================================
                        // SEND RESET LINK
                        // ================================================
                        _buildResetButton(),

                        SizedBox(height: compactHeight ? 12 : 16),

                        // ================================================
                        // BACK
                        // ================================================
                        _buildBackButton(),

                        SizedBox(height: compactHeight ? 8 : 11),

                        // ================================================
                        // INFORMATION
                        // ================================================
                        _buildInformationNote(),

                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );

          // ==================================================================
          // SCROLL ONLY WHEN NEEDED
          // ==================================================================

          if (allowScrolling) {
            formContent = SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                bottom: keyboardOpen ? keyboardHeight : 0,
              ),
              child: formContent,
            );
          }

          // ==================================================================
          // PAGE
          // ==================================================================

          return Stack(
            fit: StackFit.expand,
            children: [
              _buildBackground(),

              SafeArea(child: formContent),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================================
  // BACKGROUND
  // ==========================================================================

  Widget _buildBackground() {
    return Positioned.fill(
      child: Image.asset(
        'assets/images/auth/auth_background.png',
        fit: BoxFit.cover,
        alignment: Alignment.center,
      ),
    );
  }

  // ==========================================================================
  // FORGOT PASSWORD HERO
  // ==========================================================================

  Widget _buildForgotHero({
    required double bunnyWidth,
    required double heroHeight,
  }) {
    return SizedBox(
      width: double.infinity,
      height: heroHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ==============================================================
          // TEXT
          // ==============================================================
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(right: bunnyWidth * 0.70),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Forgot', style: AppStyles.pageTitleNavy),

                  const Text('Password?', style: AppStyles.pageTitlePink),

                  const SizedBox(height: 8),

                  const Text(
                    'Enter your registered email\n'
                    'address and we\'ll send you\n'
                    'a reset link ♥',
                    style: AppStyles.pageSubtitle,
                  ),
                ],
              ),
            ),
          ),

          // ==============================================================
          // BUNNY
          // ==============================================================
          Positioned(
            right: 0,
            bottom: 0,
            child: Image.asset(
              'assets/images/bunny/bunny_question.png',
              width: bunnyWidth,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // SEND RESET LINK BUTTON
  // ==========================================================================

  Widget _buildResetButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: _authController.isLoading ? null : _handleSendResetLink,
          style: AppStyles.primaryButtonStyle(),
          child: _authController.isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Send Reset Link',
                  textAlign: TextAlign.center,
                  style: AppStyles.primaryButtonText,
                ),
        ),
      ),
    );
  }

  // ==========================================================================
  // BACK BUTTON
  // ==========================================================================

  Widget _buildBackButton() {
    return Center(
      child: TextButton(
        onPressed: _backToLogin,
        style: AppStyles.textButtonStyle(),
        child: const Text(
          'Back',
          textAlign: TextAlign.center,
          style: AppStyles.textButton,
        ),
      ),
    );
  }

  // ==========================================================================
  // INFORMATION NOTE
  // ==========================================================================

  Widget _buildInformationNote() {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.info_rounded, color: Color(0xFFD0C4F7), size: 17),

            const SizedBox(width: 8),

            Text(
              'Please make sure you enter the email used for registration.',
              maxLines: 1,
              style: AppStyles.pageSubtitle,
            ),
          ],
        ),
      ),
    );
  }
}
