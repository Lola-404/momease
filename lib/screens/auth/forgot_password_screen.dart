import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../utils/app_styles.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  // ==========================================================================
  // CONTROLLERS
  // ==========================================================================

  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  final TextEditingController _emailController =
      TextEditingController();

  final AuthController _authController =
      AuthController();

  // ==========================================================================
  // LIFECYCLE
  // ==========================================================================

  @override
  void initState() {
    super.initState();

    _authController.addListener(
      _refreshUI,
    );
  }

  @override
  void dispose() {
    _authController.removeListener(
      _refreshUI,
    );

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
    final String email =
        value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    final bool valid = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(email);

    if (!valid) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  // ==========================================================================
  // SEND RESET LINK
  // ==========================================================================

  Future<void> _handleSendResetLink() async {
    FocusScope.of(context).unfocus();

    if (_authController.isLoading) {
      return;
    }

    final bool valid =
        _formKey.currentState?.validate() ??
            false;

    if (!valid) {
      return;
    }

    final bool success =
        await _authController
            .sendPasswordResetEmail(
      email: _emailController.text.trim(),
    );

    if (!mounted) {
      return;
    }

    if (!success) {
      _showMessage(
        _authController.errorMessage ??
            'Unable to send the reset link. Please try again.',
      );

      return;
    }

    _showMessage(
      'Password reset link has been sent to your email.',
    );
  }

  // ==========================================================================
  // BACK TO LOGIN
  // ==========================================================================

  void _backToLogin() {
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
        SnackBar(
          content: Text(message),
          behavior:
              SnackBarBehavior.floating,
        ),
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
          final double screenWidth =
              constraints.maxWidth;

          final double screenHeight =
              constraints.maxHeight;

          final double keyboardHeight =
              MediaQuery.viewInsetsOf(
            context,
          ).bottom;

          final bool keyboardOpen =
              keyboardHeight > 0;

          final bool compactHeight =
              screenHeight < 750;

          final bool veryCompactHeight =
              screenHeight < 650;

          // Normally Forgot Password should not
          // visibly scroll.
          //
          // Scrolling is enabled when the keyboard
          // is open or the available screen is
          // genuinely too short.
          final bool allowScrolling =
              keyboardOpen ||
                  veryCompactHeight;

          // ==================================================================
          // RESPONSIVE WIDTH
          // ==================================================================

          final double horizontalPadding =
              (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth =
              screenWidth >= 600
                  ? AppStyles.authMaxWidth
                  : screenWidth;

          // ==================================================================
          // LOGO
          // ==================================================================

          final double logoWidth =
              (screenWidth * 0.50).clamp(
            175.0,
            225.0,
          );

          // ==================================================================
          // BUNNY
          // ==================================================================

          final double bunnyWidth =
              (screenWidth * 0.36).clamp(
            120.0,
            158.0,
          );

          // ==================================================================
          // SPACING
          // ==================================================================

          final double topSpacing =
              compactHeight
                  ? 24.0
                  : 30.0;

          final double logoBottomSpacing =
              compactHeight
                  ? 10.0
                  : 16.0;

          final double heroHeight =
              compactHeight
                  ? 132.0
                  : 145.0;

          final double fieldSpacing =
              compactHeight
                  ? 12.0
                  : 16.0;

          Widget content = SafeArea(
            child: LayoutBuilder(
              builder: (
                context,
                safeConstraints,
              ) {
                final double availableHeight =
                    safeConstraints.maxHeight;

                return ConstrainedBox(
                  constraints:
                      BoxConstraints(
                    minHeight:
                        availableHeight,
                  ),
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(
                      horizontal:
                          horizontalPadding,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(
                          maxWidth:
                              contentMaxWidth,
                        ),
                        child: Padding(
                          padding:
                              EdgeInsets.only(
                            top: topSpacing,
                            bottom:
                                compactHeight
                                    ? 12
                                    : 20,
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize:
                                  MainAxisSize
                                      .min,
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                // ============================================
                                // LOGO
                                // ============================================

                                Center(
                                  child:
                                      Image.asset(
                                    'assets/images/branding/momease_logo.png',
                                    width:
                                        logoWidth,
                                    fit: BoxFit
                                        .contain,
                                  ),
                                ),

                                SizedBox(
                                  height:
                                      logoBottomSpacing,
                                ),

                                // ============================================
                                // HERO
                                // ============================================

                                _buildForgotHero(
                                  bunnyWidth:
                                      bunnyWidth,
                                  heroHeight:
                                      heroHeight,
                                ),

                                SizedBox(
                                  height:
                                      compactHeight
                                          ? 8
                                          : 12,
                                ),

                                // ============================================
                                // EMAIL
                                // ============================================

                                const Text(
                                  'Email Address',
                                  style:
                                      AppStyles
                                          .inputLabel,
                                ),

                                const SizedBox(
                                  height: 6,
                                ),

                                TextFormField(
                                  controller:
                                      _emailController,
                                  keyboardType:
                                      TextInputType
                                          .emailAddress,
                                  textInputAction:
                                      TextInputAction
                                          .done,
                                  autofillHints:
                                      const [
                                    AutofillHints
                                        .email,
                                  ],
                                  autocorrect:
                                      false,
                                  enableSuggestions:
                                      false,
                                  validator:
                                      _validateEmail,
                                  onFieldSubmitted:
                                      (_) {
                                    if (!_authController
                                        .isLoading) {
                                      _handleSendResetLink();
                                    }
                                  },
                                  style:
                                      AppStyles
                                          .inputText,
                                  decoration:
                                      AppStyles
                                          .inputDecoration(
                                    hintText:
                                        'you@example.com',
                                    prefixIcon: Icons
                                        .mail_outline_rounded,
                                  ),
                                ),

                                SizedBox(
                                  height:
                                      fieldSpacing,
                                ),

                                // ============================================
                                // SEND RESET LINK
                                // ============================================

                                _buildResetButton(),

                                SizedBox(
                                  height:
                                      compactHeight
                                          ? 12
                                          : 16,
                                ),

                                // ============================================
                                // BACK TO LOGIN
                                // ============================================

                                _buildBackButton(),

                                SizedBox(
                                  height:
                                      compactHeight
                                          ? 8
                                          : 11,
                                ),

                                // ============================================
                                // INFORMATION
                                // ============================================

                                _buildInformationNote(),

                                const SizedBox(
                                  height: 16,
                                ),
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
          );

          if (!allowScrolling) {
            return Stack(
              fit: StackFit.expand,
              children: [
                _buildBackground(),
                content,
              ],
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              _buildBackground(),

              SingleChildScrollView(
                physics:
                    const ClampingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior
                        .onDrag,
                child: content,
              ),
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
          Align(
            alignment:
                Alignment.centerLeft,
            child: Padding(
              padding:
                  EdgeInsets.only(
                right:
                    bunnyWidth * 0.70,
              ),
              child: Column(
                mainAxisSize:
                    MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  // ==========================================================
                  // TITLE
                  // ==========================================================

                  const Text(
                    'Forgot',
                    style:
                        AppStyles
                            .pageTitleNavy,
                  ),

                  const Text(
                    'Password?',
                    style:
                        AppStyles
                            .pageTitlePink,
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  // ==========================================================
                  // SUBTITLE
                  // ==========================================================

                  const Text(
                    'Enter your registered email\n'
                    'address and we\'ll send you\n'
                    'a reset link ♥',
                    style:
                        AppStyles
                            .pageSubtitle,
                  ),
                ],
              ),
            ),
          ),

          // ================================================================
          // BUNNY
          // ================================================================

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
      height:
          AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration:
            AppStyles
                .primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed:
              _authController.isLoading
                  ? null
                  : _handleSendResetLink,
          style:
              AppStyles
                  .primaryButtonStyle(),
          child:
              _authController.isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child:
                          CircularProgressIndicator(
                        strokeWidth:
                            2.2,
                        color:
                            Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisSize:
                          MainAxisSize.min,
                      mainAxisAlignment:
                          MainAxisAlignment
                              .center,
                      children: [
                        Text(
                          'Send Reset Link',
                          style:
                              AppStyles
                                  .primaryButtonText,
                        ),

                        SizedBox(
                          width: 14,
                        ),

                        Icon(
                          Icons
                              .arrow_forward_rounded,
                          color:
                              Colors.white,
                          size:
                              AppStyles
                                  .buttonIconSize,
                        ),
                      ],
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
      child: TextButton.icon(
        onPressed: _backToLogin,
        style:
            AppStyles
                .textButtonStyle(),
        icon: const Icon(
          Icons.arrow_back_rounded,
          size: 18,
        ),
        label: const Text(
          'Back to Log In',
          style:
              AppStyles.textButton,
        ),
      ),
    );
  }

  // ==========================================================================
  // INFORMATION NOTE
  // ==========================================================================

  Widget _buildInformationNote() {
    return Center(
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(
          maxWidth: 310,
        ),
        child: Row(
          mainAxisSize:
              MainAxisSize.min,
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            const Padding(
              padding:
                  EdgeInsets.only(
                top: 1,
              ),
              child: Icon(
                Icons.info_rounded,
                color:
                    Color(0xFFD0C4F7),
                size: 17,
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            Flexible(
              child: RichText(
                text: TextSpan(
                  style:
                      AppStyles
                          .pageSubtitle,
                  children: const [
                    TextSpan(
                      text:
                          'Please make sure you enter the email\n'
                          'used for registration. ',
                    ),
                    TextSpan(
                      text: '♥',
                      style:
                          TextStyle(
                        color:
                            AppStyles
                                .pink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}