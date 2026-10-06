import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../utils/app_styles.dart';

import '../home/pregnant_home_screen.dart';
import 'forgot_password_screen.dart';
import 'role_selection_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // ==========================================================================
  // CONTROLLERS
  // ==========================================================================

  final AuthController _authController = AuthController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // ==========================================================================
  // STATE
  // ==========================================================================

  bool _obscurePassword = true;
  bool _isLoading = false;

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _authController.dispose();

    super.dispose();
  }

  // ==========================================================================
  // VALIDATION
  // ==========================================================================

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    final bool valid =
        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

    if (!valid) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final String password = value ?? '';

    if (password.isEmpty) {
      return 'Please enter your password.';
    }

    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }

    return null;
  }

  // ==========================================================================
  // LOGIN
  // ==========================================================================

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    final bool valid = _formKey.currentState?.validate() ?? false;

    if (!valid || _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final bool success = await _authController.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) {
        return;
      }

      // ======================================================================
      // LOGIN FAILED
      // ======================================================================

      if (!success) {
        _showMessage(
          _authController.errorMessage ??
              'Unable to log in. Please try again.',
        );
        return;
      }

      // ======================================================================
      // LOGIN SUCCESS
      // ======================================================================
      //
      // Current MomEase implementation:
      //
      // Verified Pregnant Woman
      //        ↓
      // Supabase Login
      //        ↓
      // AuthController
      //        ↓
      // PregnantHomeScreen
      //
      // Caregiver and Confinement Provider role-based routing
      // will be connected when their Home pages are implemented.
      // ======================================================================

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => const PregnantHomeScreen(),
        ),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(_friendlyLoginError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================================
  // FRIENDLY LOGIN ERROR
  // ==========================================================================

  String _friendlyLoginError(Object error) {
    final String message = error.toString().toLowerCase();

    if (message.contains('invalid login credentials') ||
        message.contains('invalid_credentials')) {
      return 'Incorrect email or password.';
    }

    if (message.contains('email not confirmed') ||
        message.contains('email not verified')) {
      return 'Please verify your email before logging in.';
    }

    if (message.contains('network') ||
        message.contains('socket') ||
        message.contains('connection')) {
      return 'Unable to connect. Please check your internet connection.';
    }

    return 'Unable to log in. Please try again.';
  }

  // ==========================================================================
  // FORGOT PASSWORD
  // ==========================================================================

  void _openForgotPassword() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const ForgotPasswordScreen(),
      ),
    );
  }

  // ==========================================================================
  // CREATE ACCOUNT
  // ==========================================================================

  void _openRoleSelection() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const RoleSelectionScreen(),
      ),
    );
  }

  // ==========================================================================
  // GOOGLE
  // ==========================================================================

  void _handleGoogleLogin() {
    FocusScope.of(context).unfocus();

    _showMessage('Google Sign-In will be connected later.');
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
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;

          final double screenHeight = constraints.maxHeight;

          final double keyboardHeight =
              MediaQuery.viewInsetsOf(context).bottom;

          final bool keyboardOpen = keyboardHeight > 0;

          // ==================================================================
          // RESPONSIVE LEVELS
          // ==================================================================

          final bool compactHeight = screenHeight < 850;

          final bool veryCompactHeight = screenHeight < 700;

          final bool narrowScreen = screenWidth < 360;

          /*
           * Login should normally stay visually fixed.
           *
           * Scrolling is only needed when:
           * - keyboard is open
           * - phone is genuinely short
           * - landscape / unusual viewport
           */

          final bool allowScrolling =
              keyboardOpen || screenHeight < 650;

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
              (screenWidth * 0.39).clamp(
            128.0,
            165.0,
          );

          // ==================================================================
          // SPACING
          // ==================================================================

          final double topSpacing =
              veryCompactHeight
                  ? 16.0
                  : compactHeight
                      ? 22.0
                      : 30.0;

          final double logoBottomSpacing =
              veryCompactHeight
                  ? 7.0
                  : compactHeight
                      ? 11.0
                      : 17.0;

          final double headerHeight =
              veryCompactHeight
                  ? 125.0
                  : compactHeight
                      ? 140.0
                      : 150.0;

          final double formTopSpacing =
              veryCompactHeight
                  ? 5.0
                  : compactHeight
                      ? 8.0
                      : 12.0;

          final double fieldGap =
              veryCompactHeight
                  ? 9.0
                  : compactHeight
                      ? 12.0
                      : 15.0;

          final double sectionSpacing =
              compactHeight ? 12.0 : 16.0;

          return Stack(
            fit: StackFit.expand,
            children: [
              // ==============================================================
              // BACKGROUND
              // ==============================================================

              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth_background.png',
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
                    final double availableHeight =
                        safeConstraints.maxHeight;

                    Widget content = ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: availableHeight,
                      ),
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
                                bottom: 24,
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    // ========================================
                                    // LOGO
                                    // ========================================

                                    Center(
                                      child: Image.asset(
                                        'assets/images/momease_logo.png',
                                        width: logoWidth,
                                        fit: BoxFit.contain,
                                      ),
                                    ),

                                    SizedBox(
                                      height: logoBottomSpacing,
                                    ),

                                    // ========================================
                                    // HERO
                                    // ========================================

                                    _buildHero(
                                      bunnyWidth: bunnyWidth,
                                      headerHeight: headerHeight,
                                      narrowScreen: narrowScreen,
                                    ),

                                    SizedBox(
                                      height: formTopSpacing,
                                    ),

                                    // ========================================
                                    // EMAIL
                                    // ========================================

                                    _buildLabel('Email Address'),

                                    const SizedBox(height: 6),

                                    _buildTextField(
                                      controller:
                                          _emailController,
                                      hintText:
                                          'Enter your email address',
                                      icon:
                                          Icons.mail_outline_rounded,
                                      keyboardType:
                                          TextInputType.emailAddress,
                                      textInputAction:
                                          TextInputAction.next,
                                      validator: _validateEmail,
                                    ),

                                    SizedBox(height: fieldGap),

                                    // ========================================
                                    // PASSWORD HEADER
                                    // ========================================

                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .spaceBetween,
                                      children: [
                                        _buildLabel('Password'),
                                        _buildForgotPasswordButton(),
                                      ],
                                    ),

                                    const SizedBox(height: 5),

                                    // ========================================
                                    // PASSWORD FIELD
                                    // ========================================

                                    _buildTextField(
                                      controller:
                                          _passwordController,
                                      hintText:
                                          'Enter your password',
                                      icon:
                                          Icons.lock_outline_rounded,
                                      obscureText:
                                          _obscurePassword,
                                      textInputAction:
                                          TextInputAction.done,
                                      validator:
                                          _validatePassword,
                                      onFieldSubmitted: (_) {
                                        if (!_isLoading) {
                                          _handleLogin();
                                        }
                                      },
                                      suffixIcon: IconButton(
                                        tooltip:
                                            _obscurePassword
                                                ? 'Show password'
                                                : 'Hide password',
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          });
                                        },
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons
                                                  .visibility_off_outlined
                                              : Icons
                                                  .visibility_outlined,
                                          color:
                                              AppStyles.purple,
                                          size: AppStyles
                                              .inputIconSize,
                                        ),
                                      ),
                                    ),

                                    SizedBox(
                                      height:
                                          compactHeight
                                              ? 16
                                              : 21,
                                    ),

                                    // ========================================
                                    // LOGIN BUTTON
                                    // ========================================

                                    Padding(
                                      padding:
                                          EdgeInsets.symmetric(
                                        horizontal:
                                            (screenWidth * 0.02)
                                                .clamp(
                                          0.0,
                                          8.0,
                                        ),
                                      ),
                                      child:
                                          _buildLoginButton(),
                                    ),

                                    SizedBox(
                                      height: sectionSpacing,
                                    ),

                                    // ========================================
                                    // OR
                                    // ========================================

                                    _buildOrDivider(),

                                    SizedBox(
                                      height:
                                          compactHeight
                                              ? 11
                                              : 14,
                                    ),

                                    // ========================================
                                    // GOOGLE
                                    // ========================================

                                    Padding(
                                      padding:
                                          EdgeInsets.symmetric(
                                        horizontal:
                                            (screenWidth * 0.02)
                                                .clamp(
                                          0.0,
                                          8.0,
                                        ),
                                      ),
                                      child:
                                          _buildGoogleButton(),
                                    ),

                                    SizedBox(
                                      height: sectionSpacing,
                                    ),

                                    // ========================================
                                    // CREATE ACCOUNT
                                    // ========================================

                                    _buildCreateAccountRow(),

                                    const SizedBox(height: 12),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );

                    if (!allowScrolling) {
                      return content;
                    }

                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior
                              .onDrag,
                      physics:
                          const ClampingScrollPhysics(),
                      child: content,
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
  // HERO
  // ==========================================================================

  Widget _buildHero({
    required double bunnyWidth,
    required double headerHeight,
    required bool narrowScreen,
  }) {
    final double actualBunnyWidth =
        narrowScreen
            ? bunnyWidth * 0.90
            : bunnyWidth;

    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ==================================================================
          // WELCOME TEXT
          // ==================================================================

          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(
                right: actualBunnyWidth * 0.65,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  // ==========================================================
                  // TITLE
                  // ==========================================================

                  const Text(
                    'Welcome',
                    style: AppStyles.pageTitleNavy,
                  ),

                  const Text(
                    'Back',
                    style: AppStyles.pageTitlePink,
                  ),

                  const SizedBox(height: 8),

                  // ==========================================================
                  // SUBTITLE
                  // ==========================================================

                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Continue your journey with MomEase ♥',
                      maxLines: 1,
                      style: AppStyles.pageSubtitle,
                    ),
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
              'assets/images/bunny_with_heart.png',
              width: actualBunnyWidth,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // LABEL
  // ==========================================================================

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: AppStyles.inputLabel,
    );
  }

  // ==========================================================================
  // TEXT FIELD
  // ==========================================================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onFieldSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted,
      autocorrect: false,
      enableSuggestions: !obscureText,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  // ==========================================================================
  // FORGOT PASSWORD BUTTON
  // ==========================================================================

  Widget _buildForgotPasswordButton() {
    return TextButton(
      onPressed: _openForgotPassword,
      style: TextButton.styleFrom(
        foregroundColor: AppStyles.purple,
        minimumSize: const Size(0, 28),
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 2,
        ),
        tapTargetSize:
            MaterialTapTargetSize.shrinkWrap,
      ),
      child: const Text(
        'Forgot Password?',
        style: AppStyles.textButton,
      ),
    );
  }

  // ==========================================================================
  // LOGIN BUTTON
  // ==========================================================================

  Widget _buildLoginButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration:
            AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed:
              _isLoading ? null : _handleLogin,
          style: AppStyles.primaryButtonStyle(),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Log In',
                  style:
                      AppStyles.primaryButtonText,
                ),
        ),
      ),
    );
  }

  // ==========================================================================
  // OR DIVIDER
  // ==========================================================================

  Widget _buildOrDivider() {
    return const Row(
      children: [
        Expanded(
          child: Divider(
            color: AppStyles.divider,
            thickness: 1,
          ),
        ),
        Padding(
          padding:
              EdgeInsets.symmetric(horizontal: 17),
          child: Text(
            'or',
            style: TextStyle(
              color: AppStyles.purple,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: AppStyles.divider,
            thickness: 1,
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // GOOGLE BUTTON
  // ==========================================================================

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.secondaryButtonHeight,
      child: OutlinedButton(
        onPressed: _handleGoogleLogin,
        style: AppStyles.secondaryButtonStyle(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/google_icon.png',
              width: AppStyles.googleIconSize,
              height: AppStyles.googleIconSize,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 13),
            const Flexible(
              child: Text(
                'Continue with Google',
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style:
                    AppStyles.secondaryButtonText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // CREATE ACCOUNT
  // ==========================================================================

  Widget _buildCreateAccountRow() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment:
            WrapCrossAlignment.center,
        spacing: 4,
        children: [
          const Text(
            "Don't have an account?",
            style: AppStyles.bottomText,
          ),
          InkWell(
            onTap: _openRoleSelection,
            borderRadius:
                BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 2,
                vertical: 5,
              ),
              child: Text(
                'Create Account',
                style: AppStyles.bottomAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}