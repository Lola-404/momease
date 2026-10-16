import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/auth_controller.dart';
import '../../utils/app_styles.dart';
import '../terms_privacy_screen.dart';

class PregnantRegisterScreen extends StatefulWidget {
  const PregnantRegisterScreen({super.key});

  @override
  State<PregnantRegisterScreen> createState() => _PregnantRegisterScreenState();
}

class _PregnantRegisterScreenState extends State<PregnantRegisterScreen> {
  // ==========================================================================

  // FORM

  // ==========================================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // ==========================================================================

  // STATE

  // ==========================================================================

  bool _obscurePassword = true;

  bool _obscureConfirmPassword = true;

  bool _acceptedTerms = false;

  bool _isLoading = false;

  String _passwordStrength = '';

  // ==========================================================================

  // DISPOSE

  // ==========================================================================

  @override
  void dispose() {
    _fullNameController.dispose();

    _emailController.dispose();

    _phoneController.dispose();

    _passwordController.dispose();

    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ==========================================================================

  // CREATE ACCOUNT

  // ==========================================================================

  Future<void> _handleCreateAccount() async {
    FocusScope.of(context).unfocus();

    final bool formValid = _formKey.currentState?.validate() ?? false;

    if (!formValid || _isLoading) {
      return;
    }

    if (!_acceptedTerms) {
      await _showErrorDialog('Please agree to the Terms & Privacy Policy.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final AuthController authController = AuthController();

    try {
      final bool success = await authController.registerPregnantWoman(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
        confirmPassword: _confirmPasswordController.text,
      );

      if (!mounted) {
        return;
      }

      if (!success) {
        await _showErrorDialog(
          authController.errorMessage ??
              'Unable to create account. Please try again.',
        );
        return;
      }

      // Registration succeeded.
      // Email confirmation is enabled in Supabase,
      // so the user must verify the email before logging in.
      await _showRegistrationSuccessDialog(requiresEmailConfirmation: true);

      if (!mounted) {
        return;
      }

      // Return to Login only after the user presses OK.
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error, stackTrace) {
      debugPrint('Pregnant registration error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      await _showErrorDialog(
        'Something went wrong while creating your account. Please try again.',
      );
    } finally {
      authController.dispose();

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================================

  // GOOGLE

  // ==========================================================================

  void _handleGoogle() {
    FocusScope.of(context).unfocus();

    _showMessage('Google registration will be connected later.');
  }

  // ==========================================================================

  // LOGIN

  // ==========================================================================

  void _backToLogin() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _backToRoleSelection() {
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

  Future<void> _showRegistrationSuccessDialog({
    required bool requiresEmailConfirmation,
  }) async {
    await _showStatusDialog(
      imagePath: 'assets/images/bunny/bunny_success_message.png',
      title: 'Success',
      message: requiresEmailConfirmation
          ? 'Account created!\nPlease verify your email.'
          : 'Account created successfully!',
    );
  }

  Future<void> _showErrorDialog(String message) async {
    await _showStatusDialog(
      imagePath: 'assets/images/bunny/bunny_error_message.png',
      title: 'Oops!',
      message: message,
    );
  }

  Future<void> _showStatusDialog({
    required String imagePath,
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.28),
      builder: (dialogContext) {
        final double screenWidth = MediaQuery.sizeOf(dialogContext).width;
        final double dialogWidth = (screenWidth * 0.76).clamp(270.0, 330.0);
        final double bunnySize = (dialogWidth * 0.48).clamp(135.0, 155.0);
        final double bunnyTop = bunnySize * 0.48;

        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: EdgeInsets.fromLTRB(24, bunnyTop + 12, 24, 24),
          child: SizedBox(
            width: dialogWidth,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(24, bunnySize * 0.58, 24, 18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [Color(0xFFFF5C9F), Color(0xFF8E6BE8)],
                        ).createShader(bounds),
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: AppStyles.bottomText.copyWith(
                          height: 1.45,
                          color: AppStyles.grey,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: DecoratedBox(
                          decoration: AppStyles.primaryButtonDecoration(),
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            style: AppStyles.primaryButtonStyle(),
                            child: const Text(
                              'OK',
                              style: AppStyles.primaryButtonText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: -bunnyTop,
                  child: IgnorePointer(
                    child: Image.asset(
                      imagePath,
                      width: bunnySize,
                      height: bunnySize,
                      fit: BoxFit.contain,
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

  // ==========================================================================

  // VALIDATION

  // ==========================================================================

  String? _validateFullName(String? value) {
    final String text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Please enter your full name.';
    }

    if (text.length < 2) {
      return 'Please enter a valid full name.';
    }

    // Allow letters with normal name separators only.
    // Numbers and unusual symbols are not accepted.
    if (!RegExp(r"^[A-Za-z]+(?:[ .'-][A-Za-z]+)*$").hasMatch(text)) {
      return 'Name can only contain letters and normal name separators.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    final bool valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

    if (!valid) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  String? _validatePhone(String? value) {
    final String phone = value?.trim() ?? '';

    if (phone.isEmpty) {
      return 'Please enter your phone number.';
    }

    if (!RegExp(r'^[0-9]+$').hasMatch(phone)) {
      return 'Phone number can only contain numbers.';
    }

    // Malaysian mobile number in local format.
    // 011 / 015 use 8 subscriber digits (11 digits total).
    // Other common 01X mobile prefixes use 7 subscriber digits
    // (10 digits total).
    final bool validMalaysianMobile = RegExp(
      r'^(?:(?:011|015)[0-9]{8}|01[02-46-9][0-9]{7})$',
    ).hasMatch(phone);

    if (!validMalaysianMobile) {
      return 'Enter a valid Malaysian mobile number starting with 01.';
    }

    final String subscriberPart = phone.substring(3);
    if (RegExp(r'^([0-9])\1+$').hasMatch(subscriberPart)) {
      return 'Please enter a valid Malaysian mobile number.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final String password = value ?? '';

    if (password.isEmpty) {
      return 'Please enter your password.';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Password must include an uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Password must include a lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Password must include a number.';
    }

    if (!RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
      return 'Password must include a special character.';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final String confirmPassword = value ?? '';

    if (confirmPassword.isEmpty) {
      return 'Please confirm your password.';
    }

    if (confirmPassword != _passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  void _updatePasswordStrength(String password) {
    if (password.isEmpty) {
      setState(() {
        _passwordStrength = '';
      });

      return;
    }

    int score = 0;

    if (password.length >= 8) score++;

    if (password.length >= 12) score++;

    if (RegExp(r'[a-z]').hasMatch(password)) score++;

    if (RegExp(r'[A-Z]').hasMatch(password)) score++;

    if (RegExp(r'[0-9]').hasMatch(password)) score++;

    if (RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) score++;

    setState(() {
      if (score <= 3) {
        _passwordStrength = 'Weak';
      } else if (score <= 5) {
        _passwordStrength = 'Medium';
      } else {
        _passwordStrength = 'Strong';
      }
    });
  }

  Widget _buildPasswordStrength() {
    if (_passwordStrength.isEmpty) {
      return const SizedBox.shrink();
    }

    final double progress;

    final Color strengthColor;

    switch (_passwordStrength) {
      case 'Strong':
        progress = 1.0;

        strengthColor = AppStyles.passwordStrong;

        break;

      case 'Medium':
        progress = 0.66;

        strengthColor = AppStyles.passwordMedium;

        break;

      default:
        progress = 0.33;

        strengthColor = AppStyles.passwordWeak;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 7),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value: progress,

              minHeight: 4,

              backgroundColor: AppStyles.softPurple,

              valueColor: AlwaysStoppedAnimation<Color>(strengthColor),
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Password strength: $_passwordStrength',

            style: AppStyles.helperText.copyWith(
              color: strengthColor,

              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 3),

          const Text(
            'Use 8+ characters with uppercase, lowercase, number and special character.',

            style: AppStyles.helperText,
          ),
        ],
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

          // ==================================================================

          // RESPONSIVE LEVELS

          // ==================================================================

          final bool compactHeight = screenHeight < 850;

          final bool veryCompactHeight = screenHeight < 700;

          final bool narrowScreen = screenWidth < 360;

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

          // ==================================================================

          final double logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);

          // ==================================================================

          // BUNNY

          // ==================================================================

          final double bunnyWidth = (screenWidth * 0.34).clamp(112.0, 150.0);

          // ==================================================================

          // SPACING

          // ==================================================================

          final double topSpacing = veryCompactHeight
              ? 14.0
              : compactHeight
              ? 18.0
              : 24.0;

          final double logoBottomSpacing = veryCompactHeight
              ? 4.0
              : compactHeight
              ? 7.0
              : 10.0;

          final double headerHeight = veryCompactHeight
              ? 118.0
              : compactHeight
              ? 128.0
              : 140.0;

          final double fieldGap = veryCompactHeight
              ? 7.0
              : compactHeight
              ? 9.0
              : 11.0;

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

                    /*



                     * Registration contains several input fields,



                     * so scrolling is intentionally enabled.



                     *



                     * minHeight keeps the page filling the screen



                     * when the content fits.



                     *



                     * On short phones or when the keyboard opens,



                     * the content can scroll instead of overflowing.



                     */

                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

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

                                  bottom: 26.0,
                                ),

                                child: Form(
                                  key: _formKey,

                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,

                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,

                                    children: [
                                      // ======================================

                                      // LOGO

                                      // ======================================
                                      Center(
                                        child: Image.asset(
                                          'assets/images/branding/momease_logo.png',

                                          width: logoWidth,

                                          fit: BoxFit.contain,
                                        ),
                                      ),

                                      SizedBox(height: logoBottomSpacing),

                                      // ======================================

                                      // HEADER

                                      // ======================================
                                      _buildHeader(
                                        bunnyWidth: bunnyWidth,

                                        headerHeight: headerHeight,

                                        narrowScreen: narrowScreen,
                                      ),

                                      SizedBox(
                                        height: veryCompactHeight ? 5 : 8,
                                      ),

                                      // ======================================

                                      // FULL NAME

                                      // ======================================
                                      _buildLabel('Full Name'),

                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _fullNameController,

                                        hintText: 'Enter your full name',

                                        icon: Icons.person_outline_rounded,

                                        keyboardType: TextInputType.name,

                                        textInputAction: TextInputAction.next,

                                        validator: _validateFullName,
                                      ),

                                      SizedBox(height: fieldGap),

                                      // ======================================

                                      // EMAIL

                                      // ======================================
                                      _buildLabel('Email Address'),

                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _emailController,

                                        hintText: 'Enter your email address',

                                        icon: Icons.mail_outline_rounded,

                                        keyboardType:
                                            TextInputType.emailAddress,

                                        textInputAction: TextInputAction.next,

                                        validator: _validateEmail,
                                      ),

                                      SizedBox(height: fieldGap),

                                      // ======================================

                                      // PHONE

                                      // ======================================
                                      _buildLabel('Phone Number'),

                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _phoneController,

                                        hintText: 'Enter your phone number',

                                        icon: Icons.phone_outlined,

                                        keyboardType: TextInputType.phone,

                                        textInputAction: TextInputAction.next,

                                        validator: _validatePhone,

                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(11),
                                        ],
                                      ),

                                      SizedBox(height: fieldGap),

                                      // ======================================

                                      // PASSWORD

                                      // ======================================
                                      _buildLabel('Password'),

                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _passwordController,

                                        hintText: 'Create a password',

                                        icon: Icons.lock_outline_rounded,

                                        obscureText: _obscurePassword,

                                        textInputAction: TextInputAction.next,

                                        validator: _validatePassword,

                                        onChanged: _updatePasswordStrength,

                                        suffixIcon: IconButton(
                                          tooltip: _obscurePassword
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
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,

                                            color: AppStyles.purple,

                                            size: AppStyles.inputIconSize,
                                          ),
                                        ),
                                      ),

                                      _buildPasswordStrength(),

                                      SizedBox(height: fieldGap),

                                      // ======================================

                                      // CONFIRM PASSWORD

                                      // ======================================
                                      _buildLabel('Confirm Password'),

                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _confirmPasswordController,

                                        hintText: 'Confirm your password',

                                        icon: Icons.lock_outline_rounded,

                                        obscureText: _obscureConfirmPassword,

                                        textInputAction: TextInputAction.done,

                                        validator: _validateConfirmPassword,

                                        onFieldSubmitted: (_) {
                                          if (!_isLoading) {
                                            _handleCreateAccount();
                                          }
                                        },

                                        suffixIcon: IconButton(
                                          tooltip: _obscureConfirmPassword
                                              ? 'Show password'
                                              : 'Hide password',

                                          onPressed: () {
                                            setState(() {
                                              _obscureConfirmPassword =
                                                  !_obscureConfirmPassword;
                                            });
                                          },

                                          icon: Icon(
                                            _obscureConfirmPassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,

                                            color: AppStyles.purple,

                                            size: AppStyles.inputIconSize,
                                          ),
                                        ),
                                      ),

                                      SizedBox(height: compactHeight ? 7 : 9),

                                      // ======================================

                                      // TERMS

                                      // ======================================
                                      _buildTermsRow(),

                                      SizedBox(height: compactHeight ? 9 : 12),

                                      // ======================================

                                      // CREATE ACCOUNT BUTTON

                                      // ======================================
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: (screenWidth * 0.02)
                                              .clamp(0.0, 8.0),
                                        ),

                                        child: _buildCreateAccountButton(),
                                      ),

                                      SizedBox(height: compactHeight ? 8 : 11),

                                      // ======================================

                                      // OR

                                      // ======================================
                                      _buildOrDivider(),

                                      SizedBox(height: compactHeight ? 8 : 10),

                                      // ======================================

                                      // GOOGLE

                                      // ======================================
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: (screenWidth * 0.02)
                                              .clamp(0.0, 8.0),
                                        ),

                                        child: _buildGoogleButton(),
                                      ),

                                      SizedBox(height: compactHeight ? 8 : 10),

                                      // ======================================

                                      // LOGIN

                                      // ======================================
                                      _buildLoginRow(),

                                      const SizedBox(height: 4),

                                      _buildBackButton(),

                                      const SizedBox(height: 20),
                                    ],
                                  ),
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
    required double bunnyWidth,

    required double headerHeight,

    required bool narrowScreen,
  }) {
    final double actualBunnyWidth = narrowScreen
        ? bunnyWidth * 0.90
        : bunnyWidth;

    return SizedBox(
      width: double.infinity,

      height: headerHeight,

      child: Stack(
        clipBehavior: Clip.none,

        children: [
          // ================================================================

          // TITLE + SUBTITLE

          // ================================================================
          Align(
            alignment: Alignment.centerLeft,

            child: Padding(
              padding: EdgeInsets.only(right: actualBunnyWidth * 0.68),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  // ========================================================

                  // TITLE

                  // ========================================================
                  const FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: Text(
                      'Create New',

                      maxLines: 1,

                      style: AppStyles.pageTitleNavy,
                    ),
                  ),

                  const FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: Text(
                      'Account',

                      maxLines: 1,

                      style: AppStyles.pageTitlePink,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // ========================================================

                  // SUBTITLE

                  // ========================================================
                  const FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: Text(
                      'Start your journey with MomEase ♥',

                      maxLines: 1,

                      style: AppStyles.pageSubtitle,
                    ),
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
              'assets/images/bunny/bunny_with_note.png',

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
    return Text(text, style: AppStyles.inputLabel);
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

    ValueChanged<String>? onChanged,

    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,

      keyboardType: keyboardType,

      textInputAction: textInputAction,

      obscureText: obscureText,

      validator: validator,

      onFieldSubmitted: onFieldSubmitted,

      onChanged: onChanged,

      inputFormatters: inputFormatters,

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

  // TERMS

  // ==========================================================================

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 25,
          height: 25,
          child: Checkbox(
            value: _acceptedTerms,
            onChanged: (value) {
              setState(() {
                _acceptedTerms = value ?? false;
              });
            },
            activeColor: AppStyles.pink,
            checkColor: Colors.white,
            side: const BorderSide(color: Color(0xFFFF9BC4), width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 3,
            children: [
              Text(
                'I agree to the',
                style: AppStyles.bottomText.copyWith(color: AppStyles.grey),
              ),
              InkWell(
                onTap: () {
                  FocusScope.of(context).unfocus();

                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const TermsPrivacyScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 3,
                  ),
                  child: Text(
                    'Terms & Privacy Policy',
                    style: AppStyles.textButton.copyWith(
                      color: AppStyles.purple,
                      decoration: TextDecoration.underline,
                      decorationColor: AppStyles.purple,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================

  // CREATE ACCOUNT BUTTON

  // ==========================================================================

  Widget _buildCreateAccountButton() {
    return SizedBox(
      width: double.infinity,

      height: AppStyles.primaryButtonHeight,

      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),

        child: ElevatedButton(
          onPressed: _isLoading ? null : _handleCreateAccount,

          style: AppStyles.primaryButtonStyle(),

          child: _isLoading
              ? const SizedBox(
                  width: 20,

                  height: 20,

                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,

                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Create Account',

                  style: AppStyles.primaryButtonText,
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
        Expanded(child: Divider(color: AppStyles.divider, thickness: 1)),

        Padding(
          padding: EdgeInsets.symmetric(horizontal: 17),

          child: Text(
            'or',

            style: TextStyle(
              color: AppStyles.purple,

              fontSize: 12,

              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        Expanded(child: Divider(color: AppStyles.divider, thickness: 1)),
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
        onPressed: _handleGoogle,

        style: AppStyles.secondaryButtonStyle(),

        child: Row(
          mainAxisSize: MainAxisSize.min,

          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Image.asset(
              'assets/images/branding/google_icon.png',

              width: AppStyles.googleIconSize,

              height: AppStyles.googleIconSize,

              fit: BoxFit.contain,
            ),

            const SizedBox(width: 13),

            const Flexible(
              child: Text(
                'Continue with Google',

                maxLines: 1,

                overflow: TextOverflow.ellipsis,

                style: AppStyles.secondaryButtonText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================

  // LOGIN

  // ==========================================================================

  Widget _buildLoginRow() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,

        crossAxisAlignment: WrapCrossAlignment.center,

        spacing: 4,

        children: [
          const Text('Already have an account?', style: AppStyles.bottomText),

          InkWell(
            onTap: _backToLogin,

            borderRadius: BorderRadius.circular(8),

            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2, vertical: 5),

              child: Text('Log In', style: AppStyles.bottomAction),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return Center(
      child: InkWell(
        onTap: _backToRoleSelection,

        borderRadius: BorderRadius.circular(8),

        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),

          child: Text('Back', style: AppStyles.textButton),
        ),
      ),
    );
  }
}
