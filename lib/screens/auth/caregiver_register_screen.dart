import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../terms_privacy_screen.dart';

/// MomEase Caregiver Registration
///
/// Supports:
/// - Husband and Family Member registration
/// - Six-digit caregiver invitation codes
/// - Up to three caregivers per mother (enforced by Supabase)
/// - Email verification
/// - Resending verification emails
/// - MomEase Bunny-style confirmation dialog
///
/// The database is responsible for validating and activating
/// caregiver invitations. Flutter does not create caregiver links.

class CaregiverRegisterScreen extends StatefulWidget {
  const CaregiverRegisterScreen({super.key});

  @override
  State<CaregiverRegisterScreen> createState() =>
      _CaregiverRegisterScreenState();
}

class _CaregiverRegisterScreenState extends State<CaregiverRegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _linkCodeController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  String _selectedRelationship = 'husband';
  String _passwordStrength = '';

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;
  bool _registrationSubmitted = false;
  bool _isResendingEmail = false;

  static const Duration _registrationTimeout = Duration(seconds: 35);

  static const Duration _resendTimeout = Duration(seconds: 30);

  static const String _emailRedirectUrl =
      'https://momease-email-verification.kyooi-pb22.workers.dev/email-verified.html';

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _linkCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ============================================================
  // FEEDBACK
  // ============================================================

  void _showError(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showError(context, message: message);
  }

  void _showInfo(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showInfo(context, message: message);
  }

  // ============================================================
  // CREATE ACCOUNT
  // ============================================================

  Future<void> _handleCreateAccount() async {
    if (_isLoading || _registrationSubmitted) return;

    FocusScope.of(context).unfocus();

    final bool isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid) return;

    if (!_acceptedTerms) {
      _showError('Please agree to the Terms & Privacy Policy.');
      return;
    }

    final String fullName = _fullNameController.text.trim();

    final String email = _emailController.text.trim().toLowerCase();

    final String phone = _phoneController.text.trim();

    final String linkCode = _linkCodeController.text.trim();

    final String password = _passwordController.text;

    final String relationship = _selectedRelationship;

    if (!RegExp(r'^\d{6}$').hasMatch(linkCode)) {
      _showError('Please enter a valid 6-digit invitation code.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final SupabaseClient supabase = Supabase.instance.client;

      if (supabase.auth.currentUser != null) {
        _showError('Please log out before creating a caregiver account.');
        return;
      }

      final AuthResponse response = await supabase.auth
          .signUp(
            email: email,
            password: password,
            emailRedirectTo: _emailRedirectUrl,
            data: <String, dynamic>{
              'role': 'caregiver',
              'full_name': fullName,
              'phone_number': phone,
              'relationship': relationship,
              'caregiver_link_code': linkCode,
            },
          )
          .timeout(_registrationTimeout);

      if (response.user == null) {
        throw const AuthException('Signup request was not accepted.');
      }

      if (!mounted) return;

      // A successful signup response does not guarantee
      // that an email was delivered or that a caregiver
      // link was activated.
      setState(() {
        _registrationSubmitted = true;
      });

      _passwordController.clear();
      _confirmPasswordController.clear();

      await _showRegistrationDialog();
    } on AuthException catch (error) {
      debugPrint('[CaregiverRegister] Auth error: ${error.message}');

      _showError(
        'Unable to register. Please check your email '
        'and invitation code.',
      );
    } on PostgrestException catch (error) {
      debugPrint('[CaregiverRegister] Database error: ${error.message}');

      _showError('Database verification failed. Please try again.');
    } catch (error, stackTrace) {
      debugPrint('[CaregiverRegister] Registration error: $error');

      debugPrintStack(
        label: 'Caregiver registration error',
        stackTrace: stackTrace,
      );

      _showError('Unable to register right now. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // RESEND VERIFICATION EMAIL
  // ============================================================

  Future<String> _resendVerificationEmail(String email) async {
    if (_validateEmail(email) != null) {
      return 'Please enter a valid email address.';
    }

    try {
      await Supabase.instance.client.auth
          .resend(
            type: OtpType.signup,
            email: email,
            emailRedirectTo: _emailRedirectUrl,
          )
          .timeout(_resendTimeout);

      return 'Email requested. Please check your inbox.';
    } on AuthException catch (error) {
      debugPrint('[CaregiverRegister] Resend error: ${error.message}');

      final String message = error.message.toLowerCase();

      if (message.contains('rate') ||
          message.contains('limit') ||
          message.contains('seconds')) {
        return 'Please wait before requesting another email.';
      }

      return 'Unable to resend: ${error.message}';
    } catch (error) {
      debugPrint('[CaregiverRegister] Resend error: $error');

      return 'Unable to resend. Please try again.';
    }
  }

  // ============================================================
  // EMAIL VERIFICATION POPUP
  // ============================================================

  Future<void> _showRegistrationDialog() async {
    if (!mounted) return;

    final String registeredEmail = _emailController.text.trim().toLowerCase();

    String? feedback;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            final double width = (MediaQuery.sizeOf(dialogContext).width * 0.76)
                .clamp(270.0, 330.0);

            final double bunnySize = (width * 0.48).clamp(135.0, 155.0);

            Future<void> handleResend() async {
              if (_isResendingEmail) return;

              updateDialog(() {
                _isResendingEmail = true;
                feedback = null;
              });

              final String result = await _resendVerificationEmail(
                registeredEmail,
              );

              if (!dialogContext.mounted) return;

              updateDialog(() {
                _isResendingEmail = false;
                feedback = result;
              });
            }

            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width),
                child: SingleChildScrollView(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        width: width,
                        margin: EdgeInsets.only(top: bunnySize * 0.48),
                        padding: EdgeInsets.fromLTRB(
                          24,
                          bunnySize * 0.57,
                          24,
                          22,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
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
                            Text(
                              'Check Your Email',
                              textAlign: TextAlign.center,
                              style: AppStyles.pageTitleNavy.copyWith(
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                color: AppStyles.pink,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              'Please check for a verification email sent to:',
                              textAlign: TextAlign.center,
                              style: AppStyles.inputText.copyWith(
                                color: AppStyles.textGrey,
                                height: 1.45,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              registeredEmail,
                              textAlign: TextAlign.center,
                              style: AppStyles.inputText.copyWith(
                                color: AppStyles.navy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'Verify your email before logging in.',
                              textAlign: TextAlign.center,
                              style: AppStyles.inputText.copyWith(
                                color: AppStyles.textGrey,
                                height: 1.45,
                              ),
                            ),

                            if (feedback != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                feedback!,
                                textAlign: TextAlign.center,
                                style: AppStyles.helperText.copyWith(
                                  color: AppStyles.navy,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],

                            const SizedBox(height: 20),

                            AppStyles.primaryActionButton(
                              label: 'Back to Login',
                              onPressed: _isResendingEmail
                                  ? null
                                  : () {
                                      Navigator.of(dialogContext).pop();

                                      if (mounted) {
                                        _backToLogin();
                                      }
                                    },
                            ),

                            const SizedBox(height: 8),

                            TextButton.icon(
                              onPressed: _isResendingEmail
                                  ? null
                                  : handleResend,
                              icon: _isResendingEmail
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.mark_email_unread_outlined,
                                    ),
                              label: Text(
                                _isResendingEmail
                                    ? 'Sending...'
                                    : 'Resend Verification Email',
                              ),
                              style: AppStyles.textButtonStyle(),
                            ),

                            TextButton(
                              onPressed: _isResendingEmail
                                  ? null
                                  : () {
                                      Navigator.of(dialogContext).pop();

                                      if (!mounted) {
                                        return;
                                      }

                                      setState(() {
                                        _registrationSubmitted = false;
                                        _emailController.clear();
                                        _passwordController.clear();
                                        _confirmPasswordController.clear();
                                        _passwordStrength = '';
                                      });

                                      _formKey.currentState?.reset();

                                      _showInfo(
                                        'Please enter the correct email address.',
                                      );
                                    },
                              style: AppStyles.textButtonStyle(),
                              child: const Text('Wrong email? Try again'),
                            ),
                          ],
                        ),
                      ),

                      Positioned(
                        top: 0,
                        child: IgnorePointer(
                          child: Image.asset(
                            'assets/images/bunny/bunny_success_message.png',
                            width: bunnySize,
                            height: bunnySize,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return SizedBox(
                                width: bunnySize,
                                height: bunnySize,
                                child: Icon(
                                  Icons.mark_email_unread_outlined,
                                  color: AppStyles.pink,
                                  size: bunnySize * 0.60,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  void _backToLogin() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _backToRoleSelection() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop();
  }

  // ============================================================
  // VALIDATION
  // ============================================================

  String? _validateFullName(String? value) {
    final String text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Please enter your full name.';
    }

    if (text.length < 2) {
      return 'Name must contain at least 2 letters.';
    }

    if (!RegExp(r'^[A-Za-z]+(?: [A-Za-z]+)*$').hasMatch(text)) {
      return 'Use English letters and spaces only.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  String? _validatePhone(String? value) {
    final String raw = (value ?? '').trim();

    if (raw.isEmpty) {
      return 'Please enter your Malaysian mobile number.';
    }

    final String compact = raw.replaceAll(RegExp(r'[\s()-]'), '');

    if (!RegExp(r'^\+?[0-9]+$').hasMatch(compact)) {
      return 'Enter a valid phone number.';
    }

    final String local = compact.startsWith('+60')
        ? '0${compact.substring(3)}'
        : compact;

    final bool valid = RegExp(
      r'^01(?:1[0-9]{8}|5[0-9]{7,8}|[02346789][0-9]{7})$',
    ).hasMatch(local);

    if (!valid) {
      return 'Enter a valid Malaysia mobile number.';
    }

    return null;
  }

  String? _validateLinkCode(String? value) {
    final String code = value?.trim() ?? '';

    if (code.isEmpty) {
      return 'Please enter the caregiver link code.';
    }

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      return 'Link code must contain exactly 6 digits.';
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
    final String confirm = value ?? '';

    if (confirm.isEmpty) {
      return 'Please confirm your password.';
    }

    if (confirm != _passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  // ============================================================
  // PASSWORD STRENGTH
  // ============================================================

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
    if (RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
      score++;
    }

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

    double progress;
    Color strengthColor;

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
            'Use 8+ characters with uppercase, lowercase, '
            'number and special character.',
            style: AppStyles.helperText,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD SCREEN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;

          final double screenHeight = constraints.maxHeight;

          final bool compactHeight = screenHeight < 850;

          final bool veryCompactHeight = screenHeight < 700;

          final bool narrowScreen = screenWidth < 360;

          final double horizontalPadding = (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          final double logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);

          final double bunnyWidth = (screenWidth * 0.34).clamp(112.0, 150.0);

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
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth/auth_background.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: safeConstraints.maxHeight,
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
                                  bottom: 26,
                                ),
                                child: Form(
                                  key: _formKey,
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Center(
                                        child: Image.asset(
                                          'assets/images/branding/momease_logo.png',
                                          width: logoWidth,
                                          fit: BoxFit.contain,
                                        ),
                                      ),

                                      SizedBox(height: logoBottomSpacing),

                                      _buildHeader(
                                        bunnyWidth: bunnyWidth,
                                        headerHeight: headerHeight,
                                      ),

                                      SizedBox(
                                        height: veryCompactHeight ? 5 : 8,
                                      ),

                                      _buildLabel('Full Name'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _fullNameController,
                                        hintText: 'Enter your full name',
                                        icon: Icons.person_outline_rounded,
                                        keyboardType: TextInputType.name,
                                        textInputAction: TextInputAction.next,
                                        validator: _validateFullName,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[A-Za-z ]'),
                                          ),
                                          LengthLimitingTextInputFormatter(60),
                                        ],
                                      ),

                                      SizedBox(height: fieldGap),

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

                                      _buildLabel('Phone Number'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _phoneController,
                                        hintText:
                                            'e.g. 0123456789 or +60123456789',
                                        icon: Icons.phone_outlined,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        validator: _validatePhone,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9+]'),
                                          ),
                                          TextInputFormatter.withFunction((
                                            oldValue,
                                            newValue,
                                          ) {
                                            final value = newValue.text;

                                            final maxLength =
                                                value.startsWith('+') ? 13 : 11;

                                            if (value.length > maxLength ||
                                                '+'.allMatches(value).length >
                                                    1 ||
                                                (value.contains('+') &&
                                                    !value.startsWith('+'))) {
                                              return oldValue;
                                            }

                                            return newValue;
                                          }),
                                        ],
                                      ),

                                      SizedBox(height: fieldGap),

                                      _buildLabel('Relationship'),
                                      const SizedBox(height: 6),

                                      _buildRelationshipSelector(
                                        narrowScreen: narrowScreen,
                                      ),

                                      SizedBox(height: fieldGap),

                                      _buildLabel('Caregiver Link Code'),
                                      const SizedBox(height: 5),

                                      _buildLinkCodeField(),

                                      SizedBox(height: fieldGap),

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
                                          if (!_isLoading &&
                                              !_registrationSubmitted) {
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

                                      _buildTermsRow(),

                                      SizedBox(height: compactHeight ? 9 : 12),

                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: (screenWidth * 0.02)
                                              .clamp(0.0, 8.0),
                                        ),
                                        child: _buildCreateAccountButton(),
                                      ),

                                      SizedBox(height: compactHeight ? 8 : 11),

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

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader({
    required double bunnyWidth,
    required double headerHeight,
  }) {
    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(right: bunnyWidth * 0.68),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Create Caregiver',
                      maxLines: 1,
                      style: AppStyles.pageTitleNavy,
                    ),
                  ),

                  const Text('Account', style: AppStyles.pageTitlePink),

                  const SizedBox(height: 8),

                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Join MomEase to support your loved one ♥',
                      maxLines: 1,
                      style: AppStyles.pageSubtitle,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            right: 0,
            bottom: 0,
            child: Image.asset(
              'assets/images/bunny/bunny_with_note.png',
              width: bunnyWidth,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LABEL AND TEXT FIELD
  // ============================================================

  Widget _buildLabel(String text) {
    return Text(text, style: AppStyles.inputLabel);
  }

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
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      autocorrect: false,
      enabled: !_isLoading && !_registrationSubmitted,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  // ============================================================
  // RELATIONSHIP
  // ============================================================

  Widget _buildRelationshipSelector({required bool narrowScreen}) {
    if (narrowScreen) {
      return Column(
        children: [
          _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon: Icons.favorite_border_rounded,
          ),

          const SizedBox(height: 8),

          _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon: Icons.people_outline_rounded,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon: Icons.favorite_border_rounded,
          ),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon: Icons.people_outline_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildRelationshipButton({
    required String value,
    required String text,
    required IconData icon,
  }) {
    final bool selected = _selectedRelationship == value;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: (_isLoading || _registrationSubmitted)
            ? null
            : () {
                setState(() {
                  _selectedRelationship = value;
                });
              },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          width: double.infinity,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppStyles.softPinkBackground
                : Colors.white.withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(0xFFFFA7C9)
                  : const Color(0xFFD9CCF6),
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppStyles.pink : AppStyles.purple,
              ),

              const SizedBox(width: 7),

              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: AppStyles.textButton.copyWith(
                      color: selected ? AppStyles.pink : AppStyles.purple,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CAREGIVER LINK CODE
  // ============================================================

  Widget _buildLinkCodeField() {
    return TextFormField(
      controller: _linkCodeController,
      enabled: !_isLoading && !_registrationSubmitted,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      maxLength: 6,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      validator: _validateLinkCode,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      autocorrect: false,
      style: AppStyles.inputText.copyWith(letterSpacing: 1),
      decoration:
          AppStyles.inputDecoration(
            hintText: 'Enter 6-digit link code',
            prefixIcon: Icons.link_rounded,
          ).copyWith(
            counterText: '',
            helperText: '6 digits • valid for 15 minutes',
            helperStyle: AppStyles.helperText,
            helperMaxLines: 2,
          ),
    );
  }

  // ============================================================
  // TERMS AND PRIVACY
  // ============================================================

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 25,
          height: 25,
          child: Checkbox(
            value: _acceptedTerms,
            onChanged: (_isLoading || _registrationSubmitted)
                ? null
                : (value) {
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
            runSpacing: 2,
            children: [
              const Text('I agree to the', style: AppStyles.termsText),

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
                    style: AppStyles.termsAction.copyWith(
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

  // ============================================================
  // CREATE ACCOUNT BUTTON
  // ============================================================

  Widget _buildCreateAccountButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: (_isLoading || _registrationSubmitted)
              ? null
              : _handleCreateAccount,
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
              : Text(
                  _registrationSubmitted
                      ? 'Check Your Email'
                      : 'Create Account',
                  style: AppStyles.primaryButtonText,
                ),
        ),
      ),
    );
  }

  // ============================================================
  // LOGIN AND BACK
  // ============================================================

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
